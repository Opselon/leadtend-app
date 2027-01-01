import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/business_directory_profile_dialog.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/business_settings_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Registered businesses: multiple per account, onboarding
/// progress, team invitations, documents and verification status.
/// All data is live from the API; errors are shown, never hidden.
class BusinessesPage extends ConsumerStatefulWidget {
  const BusinessesPage({super.key});

  @override
  ConsumerState<BusinessesPage> createState() => _BusinessesPageState();
}

class _BusinessesPageState extends ConsumerState<BusinessesPage> {
  List<JsonMap> _businesses = const [];
  List<JsonMap> _invitations = const [];
  JsonMap? _stats;
  String? _statsError;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ds = ref.read(contentBusinessRepositoryProvider);
    // Exact view key only: without customer.businesses.view the
    // stats endpoint is never fetched.
    final canViewStats = ref
        .read(capabilitiesProvider)
        .has(Perm.customerBusinessesView);
    final businesses = await ds.businesses();
    final invitations = await ds.myInvitations();
    final stats = canViewStats ? await ds.businessStats() : null;
    if (!mounted) return;
    setState(() {
      _loading = false;
      businesses.fold(
        (body) => _businesses = itemsOf(body),
        (failure) => _error = failure.message,
      );
      invitations.fold(
        (body) => _invitations = itemsOf(body),
        (_) => _invitations = const [],
      );
      stats?.fold(
        (body) {
          _stats = body;
          _statsError = null;
        },
        (failure) {
          _stats = null;
          _statsError = failure.message;
        },
      );
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _accept(JsonMap invitation) async {
    final id = invitation.str('id');
    if (id == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .acceptInvitation(id);
    if (!mounted) return;
    result.fold((_) {
      _snack('Invitation accepted.');
      _load();
    }, (failure) => _snack(failure.message));
  }

  Future<void> _create() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _BusinessFormDialog(),
    );
    if (created == true && mounted) {
      _snack('Business registered.');
      unawaited(_load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final canManage =
        caps.has(Perm.customerBusinessesManage) || caps.isCustomer;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PageHeader(
            title: 'My businesses',
            subtitle: 'Registered businesses, onboarding and verification',
            actions: [
              if (canManage)
                FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add_business_outlined),
                  label: const Text('Register'),
                ),
            ],
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: _body(canManage),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(bool canManage) {
    if (_loading) return const SkeletonList(rows: 4, shrinkWrap: true);
    if (_error != null) {
      return SectionCard(
        title: 'Businesses unavailable',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_statsError != null) ...[
          NoticeBanner(message: 'Business statistics: $_statsError'),
          const SizedBox(height: 16),
        ],
        if (_stats != null) ...[
          _BusinessStatsGrid(stats: _stats!),
          const SizedBox(height: 16),
        ],
        if (_invitations.isNotEmpty) ...[
          SectionCard(
            title: 'Invitations for you',
            subtitle: 'Accept to join a business team',
            child: Column(
              children: [
                for (final invitation in _invitations)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.mail_outline),
                    title: Text(invitation.str('business_name') ?? 'Business'),
                    subtitle: Text('Role: ${invitation.str('role') ?? ''}'),
                    trailing: FilledButton(
                      onPressed: () => _accept(invitation),
                      child: const Text('Accept'),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (_businesses.isEmpty)
          const EmptyState(
            icon: Icons.business_outlined,
            title: 'No businesses yet',
            message:
                'Register your first business to start onboarding and '
                'verification.',
          )
        else
          for (final business in _businesses) ...[
            _BusinessCard(
              business: business,
              canManage: canManage,
              canDirectoryProfile: ref
                  .read(capabilitiesProvider)
                  .has(Perm.customerB2bManage),
              canDownloadDocuments: ref
                  .read(capabilitiesProvider)
                  .has(Perm.customerBusinessesView),
              onChanged: _load,
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

/// Caller's own business counts (`GET /customer/businesses/stats`),
/// shown only when fetched with `customer.businesses.view`.
class _BusinessStatsGrid extends StatelessWidget {
  const _BusinessStatsGrid({required this.stats});
  final JsonMap stats;

  @override
  Widget build(BuildContext context) {
    int n(String key) => stats.integer(key) ?? 0;
    return KpiGrid(
      cards: [
        KpiCard(
          label: 'Businesses',
          value: '${n('businesses_total')}',
          hint: '${n('businesses_verified')} verified',
          icon: Icons.business_outlined,
        ),
        KpiCard(
          label: 'Pending verification',
          value: '${n('businesses_pending_verification')}',
          hint: '${n('businesses_draft')} draft',
          icon: Icons.hourglass_empty_outlined,
        ),
        KpiCard(
          label: 'Onboarded',
          value: '${n('onboarding_complete')}',
          hint: 'businesses',
          icon: Icons.check_circle_outline,
        ),
        KpiCard(
          label: 'Documents pending',
          value: '${n('documents_pending')}',
          hint: 'awaiting review',
          icon: Icons.folder_outlined,
        ),
        KpiCard(
          label: 'Invitations pending',
          value: '${n('invitations_pending')}',
          hint: 'team invites',
          icon: Icons.mail_outline,
        ),
        if (n('businesses_rejected') > 0 || n('businesses_suspended') > 0)
          KpiCard(
            label: 'Rejected / suspended',
            value:
                '${n('businesses_rejected')} / '
                '${n('businesses_suspended')}',
            hint: 'businesses',
            icon: Icons.block_outlined,
          ),
      ],
    );
  }
}

class _BusinessCard extends ConsumerWidget {
  const _BusinessCard({
    required this.business,
    required this.canManage,
    required this.canDirectoryProfile,
    required this.canDownloadDocuments,
    required this.onChanged,
  });
  final JsonMap business;
  final bool canManage;

  /// Exact `customer.b2b.manage` key; without it there is no
  /// directory-profile affordance at all.
  final bool canDirectoryProfile;

  /// Exact `customer.businesses.view` key for document download.
  final bool canDownloadDocuments;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final percent = business.integer('onboarding_percent') ?? 0;
    final missing = business.stringList('missing_steps');
    final status = business.str('status') ?? 'draft';
    return SectionCard(
      title: business.str('name') ?? 'Business',
      subtitle: [
        business.str('industry') ?? business.str('category'),
        business.str('city'),
        business.str('country'),
      ].whereType<String>().join(' · '),
      trailing: Chip(label: Text(status.replaceAll('_', ' '))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: LinearProgressIndicator(value: percent / 100)),
              const SizedBox(width: 12),
              Text('$percent% onboarded'),
            ],
          ),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Next: ${missing.join(', ')}'),
          ],
          if (business.str('verification_note') != null) ...[
            const SizedBox(height: 8),
            Text('Verification note: ${business.str('verification_note')}'),
          ],
          const SizedBox(height: 8),
          Text(
            '${business.integer('member_count') ?? 0} members · '
            '${business.integer('document_count') ?? 0} documents · '
            'your role: ${business.str('my_role') ?? ''}',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _details(context, ref),
                icon: const Icon(Icons.info_outline),
                label: const Text('Details'),
              ),
              if (canManage && (status == 'draft' || status == 'rejected'))
                FilledButton.icon(
                  onPressed: () => _submit(context, ref),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Submit for verification'),
                ),
              if (canManage)
                OutlinedButton.icon(
                  onPressed: () => _invite(context, ref),
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('Invite team'),
                ),
              if (canManage &&
                  (business.str('my_role') == 'owner' ||
                      business.str('my_role') == 'admin'))
                OutlinedButton.icon(
                  key: const Key('business-settings'),
                  onPressed: () => _settings(context, ref),
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('Settings'),
                ),
              if (canManage)
                OutlinedButton.icon(
                  onPressed: () => _edit(context, ref),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
              OutlinedButton.icon(
                onPressed: () => _documents(context, ref),
                icon: const Icon(Icons.folder_outlined),
                label: const Text('Documents'),
              ),
              if (canDirectoryProfile)
                OutlinedButton.icon(
                  onPressed: () => _directoryProfile(context),
                  icon: const Icon(Icons.storefront_outlined),
                  label: const Text('Directory profile'),
                ),
              OutlinedButton.icon(
                onPressed: () => _team(context, ref),
                icon: const Icon(Icons.group_outlined),
                label: const Text('Team'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final id = business.str('id');
    if (id == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .submitVerification(id);
    if (!context.mounted) return;
    result.fold(
      (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Submitted for verification.')),
        );
        onChanged();
      },
      (failure) =>
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  Future<void> _invite(BuildContext context, WidgetRef ref) async {
    final id = business.str('id');
    if (id == null) return;
    final controller = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Invite team member'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Invite'),
          ),
        ],
      ),
    );
    if (email == null || email.isEmpty || !context.mounted) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .inviteToBusiness(id, {'email': email, 'role': 'member'});
    if (!context.mounted) return;
    result.fold(
      (_) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Invitation sent.')));
        onChanged();
      },
      (failure) =>
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _BusinessFormDialog(business: business),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Business updated.')));
      onChanged();
    }
  }

  Future<void> _settings(BuildContext context, WidgetRef ref) async {
    final saved = await showBusinessSettingsDialog(context, business);
    if (saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Business settings updated.')),
      );
      onChanged();
    }
  }

  Future<void> _documents(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _DocumentsDialog(
        business: business,
        canManage: canManage,
        canDownload: canDownloadDocuments,
      ),
    );
    onChanged();
  }

  Future<void> _directoryProfile(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => BusinessDirectoryProfileDialog(business: business),
    );
  }

  Future<void> _team(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _TeamDialog(business: business, canManage: canManage),
    );
    onChanged();
  }

  Future<void> _details(BuildContext context, WidgetRef ref) async {
    final id = business.str('id');
    if (id == null) return;
    final ds = ref.read(contentBusinessRepositoryProvider);
    final members = await ds.businessMembers(id);
    final documents = await ds.businessDocuments(id);
    final events = await ds.verificationEvents(id);
    if (!context.mounted) return;
    String lines(Result<JsonMap> result, String Function(JsonMap) format) =>
        result.fold((body) {
          final items = itemsOf(body);
          return items.isEmpty ? 'None yet.' : items.map(format).join('\n');
        }, (failure) => failure.message);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(business.str('name') ?? 'Business'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Members',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                lines(
                  members,
                  (m) => '${m.str('email') ?? ''} (${m.str('role') ?? ''})',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Documents',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                lines(
                  documents,
                  (d) =>
                      '${d.str('filename') ?? ''} — ${d.str('status') ?? ''}',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Verification history',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                lines(
                  events,
                  (e) =>
                      '${e.str('from_status') ?? 'new'} → '
                      '${e.str('to_status') ?? ''}',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _BusinessFormDialog extends ConsumerStatefulWidget {
  const _BusinessFormDialog({this.business});
  final JsonMap? business;

  @override
  ConsumerState<_BusinessFormDialog> createState() =>
      _BusinessFormDialogState();
}

class _BusinessFormDialogState extends ConsumerState<_BusinessFormDialog> {
  late final _name = TextEditingController(
    text: widget.business?.str('name') ?? '',
  );
  late final _industry = TextEditingController(
    text: widget.business?.str('industry') ?? '',
  );
  late final _country = TextEditingController(
    text: widget.business?.str('country') ?? '',
  );
  late final _city = TextEditingController(
    text: widget.business?.str('city') ?? '',
  );
  late final _email = TextEditingController(
    text: widget.business?.str('email') ?? '',
  );
  late final _phone = TextEditingController(
    text: widget.business?.str('phone') ?? '',
  );
  late final _website = TextEditingController(
    text: widget.business?.str('website') ?? '',
  );
  late final _registration = TextEditingController(
    text: widget.business?.str('registration_number') ?? '',
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _name,
      _industry,
      _country,
      _city,
      _email,
      _phone,
      _website,
      _registration,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _value(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Business name is required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = <String, Object?>{
      'name': _name.text.trim(),
      'legal_name': widget.business?.str('legal_name'),
      'category': widget.business?.str('category'),
      'industry': _value(_industry),
      'country': _value(_country),
      'city': _value(_city),
      'address': widget.business?.str('address'),
      'email': _value(_email),
      'phone': _value(_phone),
      'website': _value(_website),
      'description': widget.business?.str('description'),
      'logo_url': widget.business?.str('logo_url'),
      'registration_number': _value(_registration),
    };
    final ds = ref.read(contentBusinessRepositoryProvider);
    final id = widget.business?.str('id');
    final result = id == null
        ? await ds.createBusiness(payload)
        : await ds.updateBusiness(id, payload);
    if (!mounted) return;
    result.fold(
      (_) => Navigator.pop(context, true),
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label, {bool email = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: c,
            keyboardType: email ? TextInputType.emailAddress : null,
            decoration: InputDecoration(labelText: label),
          ),
        );
    return AlertDialog(
      title: Text(
        widget.business == null ? 'Register business' : 'Edit business',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            field(_name, 'Business name *'),
            field(_industry, 'Industry'),
            field(_country, 'Country'),
            field(_city, 'City'),
            field(_email, 'Contact email', email: true),
            field(_phone, 'Phone'),
            field(_website, 'Website (https://…)'),
            field(_registration, 'Registration number'),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(
            _saving
                ? 'Saving…'
                : (widget.business == null ? 'Register' : 'Save'),
          ),
        ),
      ],
    );
  }
}

/// Registration documents: list, upload (PDF/PNG/JPEG, max 5 MiB —
/// the server verifies magic bytes), delete. No document is ever
/// shown from local state; the list reloads from the API.
class _DocumentsDialog extends ConsumerStatefulWidget {
  const _DocumentsDialog({
    required this.business,
    required this.canManage,
    required this.canDownload,
  });
  final JsonMap business;
  final bool canManage;

  /// Exact `customer.businesses.view` key; without it no
  /// download affordance is rendered and nothing is fetched.
  final bool canDownload;

  @override
  ConsumerState<_DocumentsDialog> createState() => _DocumentsDialogState();
}

class _DocumentsDialogState extends ConsumerState<_DocumentsDialog> {
  List<JsonMap> _documents = const [];
  String? _error;
  bool _loading = true;
  bool _uploading = false;
  String _kind = 'registration_certificate';

  String get _id => widget.business.str('id') ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .businessDocuments(_id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      result.fold(
        (body) => _documents = itemsOf(body),
        (failure) => _error = failure.message,
      );
    });
  }

  Future<void> _upload() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg'],
    );
    if (file == null || !mounted) return;
    // Reject oversize documents before reading them into memory when
    // the picker already reported a length; the byte check below
    // still guards platforms that report none.
    if ((file.lengthSync() ?? 0) > 5 * 1024 * 1024) {
      setState(() => _error = 'Document exceeds the 5 MiB limit.');
      return;
    }
    final List<int> bytes;
    try {
      bytes = await file.readAsBytes();
    } on Object {
      if (mounted) {
        setState(() => _error = 'Could not read that file on this device.');
      }
      return;
    }
    if (!mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      setState(() => _error = 'Document exceeds the 5 MiB limit.');
      return;
    }
    final ext = (file.extension ?? '').toLowerCase();
    final contentType = switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      _ => 'image/jpeg',
    };
    setState(() {
      _uploading = true;
      _error = null;
    });
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .uploadDocument(_id, {
          'kind': _kind,
          'filename': file.name,
          'content_type': contentType,
          'content_base64': base64Encode(bytes),
        });
    if (!mounted) return;
    setState(() => _uploading = false);
    result.fold(
      (_) => _load(),
      (failure) => setState(() => _error = failure.message),
    );
  }

  /// Downloads the document bytes and hands them straight to
  /// the platform share sheet. Bytes are never cached or
  /// persisted; refusals show verbatim in this dialog.
  Future<void> _download(JsonMap document) async {
    final documentId = document.str('id');
    if (documentId == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .downloadDocument(_id, documentId);
    if (!mounted) return;
    final bytes = result.valueOrNull;
    if (bytes == null) {
      setState(() => _error = result.failureOrNull!.message);
      return;
    }
    final filename = document.str('filename') ?? 'document';
    final share = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(bytes),
            name: filename,
            mimeType: document.str('content_type'),
          ),
        ],
        subject: filename,
      ),
    );
    if (!mounted) return;
    if (share.status == ShareResultStatus.unavailable) {
      setState(
        () => _error =
            'Sharing is not available on this device, so the '
            'document could not be handed to another app.',
      );
    }
  }

  Future<void> _delete(JsonMap document) async {
    final documentId = document.str('id');
    if (documentId == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .deleteDocument(_id, documentId);
    if (!mounted) return;
    result.fold(
      (_) => _load(),
      (failure) => setState(() => _error = failure.message),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Registration documents'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_loading)
                const LinearProgressIndicator()
              else if (_documents.isEmpty)
                const Text(
                  'No documents yet. Upload a registration certificate '
                  'to enable verification.',
                )
              else
                for (final document in _documents)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined),
                    title: Text(document.str('filename') ?? 'Document'),
                    subtitle: Text(
                      '${document.str('kind') ?? ''} · '
                      '${document.str('status') ?? ''}'
                      '${document.str('review_note') == null ? '' : ' · ${document.str('review_note')}'}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.canDownload)
                          IconButton(
                            tooltip: 'Download document',
                            icon: const Icon(Icons.download_outlined),
                            onPressed: () => _download(document),
                          ),
                        if (widget.canManage)
                          IconButton(
                            tooltip: 'Delete document',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(document),
                          ),
                      ],
                    ),
                  ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              if (widget.canManage) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _kind,
                  decoration: const InputDecoration(labelText: 'Document kind'),
                  items: const [
                    DropdownMenuItem(
                      value: 'registration_certificate',
                      child: Text('Registration certificate'),
                    ),
                    DropdownMenuItem(
                      value: 'tax_document',
                      child: Text('Tax document'),
                    ),
                    DropdownMenuItem(
                      value: 'identity',
                      child: Text('Identity'),
                    ),
                    DropdownMenuItem(
                      value: 'address_proof',
                      child: Text('Address proof'),
                    ),
                    DropdownMenuItem(value: 'other', child: Text('Other')),
                  ],
                  onChanged: (value) => setState(() => _kind = value ?? _kind),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _uploading ? null : _upload,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text(
                    _uploading
                        ? 'Uploading…'
                        : 'Upload PDF/PNG/JPEG (max 5 MiB)',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

/// Business team: members with role changes/removal and pending
/// invitations with revocation. The owner row is never removable.
class _TeamDialog extends ConsumerStatefulWidget {
  const _TeamDialog({required this.business, required this.canManage});
  final JsonMap business;
  final bool canManage;

  @override
  ConsumerState<_TeamDialog> createState() => _TeamDialogState();
}

class _TeamDialogState extends ConsumerState<_TeamDialog> {
  List<JsonMap> _members = const [];
  List<JsonMap> _invitations = const [];
  String? _error;
  bool _loading = true;

  String get _id => widget.business.str('id') ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ds = ref.read(contentBusinessRepositoryProvider);
    final members = await ds.businessMembers(_id);
    final invitations = await ds.businessInvitations(_id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      members.fold(
        (body) => _members = itemsOf(body),
        (failure) => _error = failure.message,
      );
      invitations.fold(
        (body) => _invitations = itemsOf(body),
        (_) => _invitations = const [],
      );
    });
  }

  Future<void> _setRole(JsonMap member, String role) async {
    final memberId = member.str('id');
    if (memberId == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .updateMemberRole(_id, memberId, role);
    if (!mounted) return;
    result.fold(
      (_) => _load(),
      (failure) => setState(() => _error = failure.message),
    );
  }

  Future<void> _remove(JsonMap member) async {
    final memberId = member.str('id');
    if (memberId == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .removeMember(_id, memberId);
    if (!mounted) return;
    result.fold(
      (_) => _load(),
      (failure) => setState(() => _error = failure.message),
    );
  }

  Future<void> _revoke(JsonMap invitation) async {
    final invitationId = invitation.str('id');
    if (invitationId == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .revokeInvitation(_id, invitationId);
    if (!mounted) return;
    result.fold(
      (_) => _load(),
      (failure) => setState(() => _error = failure.message),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Business team'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_loading)
                const LinearProgressIndicator()
              else ...[
                for (final member in _members)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.person_outline),
                    title: Text(
                      member.str('display_name') ??
                          member.str('email') ??
                          'Member',
                    ),
                    subtitle: Text(member.str('email') ?? ''),
                    trailing: member.str('role') == 'owner' || !widget.canManage
                        ? Chip(label: Text(member.str('role') ?? ''))
                        : Wrap(
                            spacing: 4,
                            children: [
                              DropdownButton<String>(
                                value: member.str('role') ?? 'member',
                                items: const [
                                  DropdownMenuItem(
                                    value: 'admin',
                                    child: Text('Admin'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'member',
                                    child: Text('Member'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'viewer',
                                    child: Text('Viewer'),
                                  ),
                                ],
                                onChanged: (role) {
                                  if (role != null) _setRole(member, role);
                                },
                              ),
                              IconButton(
                                tooltip: 'Remove member',
                                icon: const Icon(Icons.person_remove_outlined),
                                onPressed: () => _remove(member),
                              ),
                            ],
                          ),
                  ),
                if (_invitations.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Pending invitations',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  for (final invitation in _invitations)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.mail_outline),
                      title: Text(invitation.str('email') ?? ''),
                      subtitle: Text('Role: ${invitation.str('role') ?? ''}'),
                      trailing: widget.canManage
                          ? IconButton(
                              tooltip: 'Revoke invitation',
                              icon: const Icon(Icons.cancel_outlined),
                              onPressed: () => _revoke(invitation),
                            )
                          : null,
                    ),
                ],
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
