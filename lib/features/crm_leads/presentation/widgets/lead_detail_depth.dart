import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Lead detail depth (wave 48): contact points, media references
/// and per-attribute provenance for one lead, plus the analysis
/// job detail dialog.
///
/// Permission contract (exact backend RBAC keys): a section is
/// built and its provider watched only with the view key, so no
/// request fires without it; a write-only session
/// (`fields.lead.contact.update` / `media.manage` without the view
/// key) sees an honest notice, can still add, and fetches nothing.
/// Customers hold none of these keys and see/fetch nothing.
/// Media URLs render as text only — the app never fetches or
/// renders the remote asset.
class LeadDetailDepthSections extends StatelessWidget {
  const LeadDetailDepthSections({
    super.key,
    required this.leadId,
    required this.capabilities,
  });

  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      if (capabilities.hasAny(const [
        Perm.leadContactView,
        Perm.leadContactUpdate,
      ]))
        _ContactPointsSection(leadId, capabilities),
      if (capabilities.hasAny(const [Perm.mediaView, Perm.mediaManage]))
        _MediaSection(leadId, capabilities),
      if (capabilities.has(Perm.leadProvenanceView)) _ProvenanceSection(leadId),
    ];
    if (sections.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sections) ...[
          const SizedBox(height: 16),
          section,
        ],
      ],
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline,
          size: 18,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

Widget _asyncBody<T>(
  AsyncValue<T> value, {
  required VoidCallback onRetry,
  required Widget Function(T data) builder,
}) => value.when(
  data: builder,
  loading: () => const Padding(
    padding: EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(),
        SizedBox(height: 10),
        Text('Loading…'),
      ],
    ),
  ),
  error: (error, _) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      NoticeBanner(
        message: error is Failure
            ? error.message
            : 'Could not load this section.',
        isError: true,
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: const Text('Try again'),
      ),
    ],
  ),
);

// ------------------------------------------------------------ contact points

class _ContactPointsSection extends ConsumerWidget {
  const _ContactPointsSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canWrite = capabilities.has(Perm.leadContactUpdate);
    final addButton = canWrite
        ? IconButton(
            key: const Key('lead-contact-add'),
            tooltip: 'Add contact point',
            icon: const Icon(Icons.add),
            onPressed: () => _add(context, ref),
          )
        : null;
    if (!capabilities.has(Perm.leadContactView)) {
      // Write-only: honest notice, add still works, zero fetch.
      return SectionCard(
        title: 'Contact points',
        subtitle: 'Reachable channels for this lead',
        trailing: addButton,
        child: const _EmptyLine(
          'Contact values are hidden for your role: viewing them '
          'needs the contact-field view permission. You can still '
          'add a contact point.',
        ),
      );
    }
    return SectionCard(
      title: 'Contact points',
      subtitle: 'Reachable channels for this lead',
      trailing: addButton,
      child: _asyncBody<List<LeadContactPoint>>(
        ref.watch(leadContactPointsProvider(leadId)),
        onRetry: () => ref.invalidate(leadContactPointsProvider(leadId)),
        builder: (points) {
          if (points.isEmpty) {
            return const _EmptyLine('No contact points for this lead yet.');
          }
          return Column(
            children: [
              for (final point in points)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_channelIcon(point.channel)),
                  title: SelectableText(point.valueRaw),
                  subtitle: Text(
                    [
                      Fmt.humanize(point.channel),
                      if (point.isPrimary) 'Primary',
                      if (point.isVerified) 'Verified',
                      if (point.doNotContact) 'Do not contact',
                      if (point.source != null) Fmt.humanize(point.source),
                    ].join(' · '),
                  ),
                  trailing: canWrite
                      ? PopupMenuButton<String>(
                          tooltip: 'Contact point actions',
                          onSelected: (action) =>
                              _act(context, ref, point, action),
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit'),
                            ),
                            if (!point.isPrimary)
                              const PopupMenuItem(
                                value: 'primary',
                                child: Text('Make primary'),
                              ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ],
                        )
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final draft = await _contactPointDialog(context);
    if (draft == null || !context.mounted) return;
    final result = await ref
        .read(leadsRepositoryProvider)
        .createLeadContactPoint(
          leadId,
          channel: draft.channel,
          value: draft.value,
          isPrimary: draft.isPrimary,
          isVerified: draft.isVerified,
          doNotContact: draft.doNotContact,
        );
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(leadContactPointsProvider(leadId));
      showSnack(context, 'Contact point added.');
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    LeadContactPoint point,
    String action,
  ) async {
    final repo = ref.read(leadsRepositoryProvider);
    switch (action) {
      case 'edit':
        final draft = await _contactPointDialog(context, existing: point);
        if (draft == null || !context.mounted) return;
        final result = await repo.patchLeadContactPoint(
          leadId,
          point.id,
          value: draft.value == point.valueRaw ? null : draft.value,
          isPrimary: draft.isPrimary,
          isVerified: draft.isVerified,
          doNotContact: draft.doNotContact,
        );
        if (!context.mounted) return;
        result.fold((_) {
          ref.invalidate(leadContactPointsProvider(leadId));
          showSnack(context, 'Contact point updated.');
        }, (failure) => showSnack(context, failure.message));
      case 'primary':
        final result = await repo.patchLeadContactPoint(
          leadId,
          point.id,
          isPrimary: true,
        );
        if (!context.mounted) return;
        result.fold((_) {
          ref.invalidate(leadContactPointsProvider(leadId));
          showSnack(
            context,
            'Primary ${Fmt.humanize(point.channel).toLowerCase()} updated.',
          );
        }, (failure) => showSnack(context, failure.message));
      case 'delete':
        final confirmed = await confirmDialog(
          context,
          title: 'Delete contact point?',
          message:
              'The ${Fmt.humanize(point.channel).toLowerCase()} value '
              '"${point.valueRaw}" will be removed from this lead.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!confirmed || !context.mounted) return;
        final result = await repo.deleteLeadContactPoint(leadId, point.id);
        if (!context.mounted) return;
        result.fold((_) {
          ref.invalidate(leadContactPointsProvider(leadId));
          showSnack(context, 'Contact point deleted.');
        }, (failure) => showSnack(context, failure.message));
    }
  }
}

IconData _channelIcon(String? channel) => switch (channel) {
  'email' => Icons.mail_outline,
  'phone' || 'mobile' => Icons.phone_outlined,
  'website' => Icons.language_outlined,
  'whatsapp' || 'telegram' => Icons.chat_outlined,
  'instagram' || 'facebook' || 'linkedin' => Icons.alternate_email_outlined,
  _ => Icons.contact_phone_outlined,
};

typedef _ContactDraft = ({
  String channel,
  String value,
  bool isPrimary,
  bool isVerified,
  bool doNotContact,
});

/// Add/edit dialog. The text controller is intentionally not
/// disposed on pop (wave 47 lesson: disposing during the exit
/// animation crashes the still-mounted field).
Future<_ContactDraft?> _contactPointDialog(
  BuildContext context, {
  LeadContactPoint? existing,
}) {
  var channel = existing?.channel ?? ContactChannels.all.first;
  var isPrimary = existing?.isPrimary ?? false;
  var isVerified = existing?.isVerified ?? false;
  var doNotContact = existing?.doNotContact ?? false;
  final valueController = TextEditingController(text: existing?.valueRaw);
  return showDialog<_ContactDraft>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(
          existing == null ? 'Add contact point' : 'Edit contact point',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (existing == null)
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: const Key('lead-contact-channel'),
                  initialValue: channel,
                  decoration: const InputDecoration(labelText: 'Channel'),
                  items: [
                    for (final value in ContactChannels.all)
                      DropdownMenuItem(
                        value: value,
                        child: Text(Fmt.humanize(value)),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => channel = value ?? channel),
                )
              else
                Text(
                  'Channel: ${Fmt.humanize(channel)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('lead-contact-value'),
                controller: valueController,
                decoration: const InputDecoration(
                  labelText: 'Value',
                  hintText: 'Handle, URL or number',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Primary for this channel'),
                subtitle: const Text(
                  'Making this primary demotes the previous primary.',
                ),
                value: isPrimary,
                onChanged: (value) => setState(() => isPrimary = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Verified'),
                subtitle: const Text(
                  'Only when the value was explicitly verified.',
                ),
                value: isVerified,
                onChanged: (value) => setState(() => isVerified = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Do not contact'),
                value: doNotContact,
                onChanged: (value) => setState(() => doNotContact = value),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () {
              final value = valueController.text.trim();
              if (value.isEmpty) return;
              Navigator.of(context).pop((
                channel: channel,
                value: value,
                isPrimary: isPrimary,
                isVerified: isVerified,
                doNotContact: doNotContact,
              ));
            },
            child: Text(existing == null ? 'Add' : 'Save'),
          ),
        ],
      ),
    ),
  );
}

// --------------------------------------------------------------------- media

class _MediaSection extends ConsumerWidget {
  const _MediaSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = capabilities.has(Perm.mediaManage);
    final addButton = canManage
        ? IconButton(
            key: const Key('lead-media-add'),
            tooltip: 'Add media reference',
            icon: const Icon(Icons.add),
            onPressed: () => _add(context, ref),
          )
        : null;
    if (!capabilities.has(Perm.mediaView)) {
      return SectionCard(
        title: 'Media references',
        subtitle: 'Photo and video URLs recorded for this lead',
        trailing: addButton,
        child: const _EmptyLine(
          'Media references are hidden for your role: viewing them '
          'needs the media view permission. You can still add a '
          'reference.',
        ),
      );
    }
    return SectionCard(
      title: 'Media references',
      subtitle:
          'Photo and video URLs recorded for this lead. URLs are '
          'shown as text only — nothing is fetched or rendered.',
      trailing: addButton,
      child: _asyncBody<List<LeadMediaReference>>(
        ref.watch(leadMediaProvider(leadId)),
        onRetry: () => ref.invalidate(leadMediaProvider(leadId)),
        builder: (items) {
          if (items.isEmpty) {
            return const _EmptyLine(
              'No media references recorded for this lead.',
            );
          }
          return Column(
            children: [
              for (final item in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    item.mediaKind == 'video'
                        ? Icons.videocam_outlined
                        : Icons.photo_outlined,
                  ),
                  title: SelectableText(item.url),
                  subtitle: Text(
                    [
                      Fmt.humanize(item.mediaKind),
                      if (item.caption != null) item.caption!,
                      if (item.source != null)
                        'Source: ${Fmt.humanize(item.source)}',
                      if (item.capturedAt != null)
                        'Captured ${Fmt.dateTime(item.capturedAt)}',
                    ].join(' · '),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Copy URL',
                        icon: const Icon(Icons.copy_outlined),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: item.url),
                          );
                          if (context.mounted) {
                            showSnack(context, 'Media URL copied.');
                          }
                        },
                      ),
                      if (canManage)
                        IconButton(
                          tooltip: 'Delete media reference',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(context, ref, item),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final draft = await _mediaDialog(context);
    if (draft == null || !context.mounted) return;
    final result = await ref
        .read(leadsRepositoryProvider)
        .createLeadMedia(
          leadId,
          mediaKind: draft.kind,
          url: draft.url,
          source: draft.source,
          caption: draft.caption.isEmpty ? null : draft.caption,
        );
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(leadMediaProvider(leadId));
      showSnack(context, 'Media reference added.');
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    LeadMediaReference item,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete media reference?',
      message:
          'The reference to "${item.url}" will be removed. '
          'The remote file itself is not touched.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(leadsRepositoryProvider)
        .deleteLeadMedia(leadId, item.id);
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(leadMediaProvider(leadId));
      showSnack(context, 'Media reference deleted.');
    }, (failure) => showSnack(context, failure.message));
  }
}

typedef _MediaDraft = ({
  String kind,
  String url,
  String source,
  String caption,
});

Future<_MediaDraft?> _mediaDialog(BuildContext context) {
  var kind = MediaKinds.all.first;
  final urlController = TextEditingController();
  final sourceController = TextEditingController();
  final captionController = TextEditingController();
  return showDialog<_MediaDraft>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Add media reference'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: const Key('lead-media-kind'),
                initialValue: kind,
                decoration: const InputDecoration(labelText: 'Kind'),
                items: [
                  for (final value in MediaKinds.all)
                    DropdownMenuItem(
                      value: value,
                      child: Text(Fmt.humanize(value)),
                    ),
                ],
                onChanged: (value) => setState(() => kind = value ?? kind),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('lead-media-url'),
                controller: urlController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL',
                  hintText: 'https://…',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('lead-media-source'),
                controller: sourceController,
                decoration: const InputDecoration(
                  labelText: 'Source',
                  hintText: 'Where the URL came from',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('lead-media-caption'),
                controller: captionController,
                decoration: const InputDecoration(
                  labelText: 'Caption (optional)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () {
              final url = urlController.text.trim();
              final source = sourceController.text.trim();
              if (url.isEmpty || source.isEmpty) return;
              Navigator.of(context).pop((
                kind: kind,
                url: url,
                source: source,
                caption: captionController.text.trim(),
              ));
            },
            child: const Text('Add'),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------- provenance

class _ProvenanceSection extends ConsumerWidget {
  const _ProvenanceSection(this.leadId);
  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      title: 'Data provenance',
      subtitle: 'Where each recorded attribute came from',
      child: _asyncBody<List<LeadProvenanceEntry>>(
        ref.watch(leadProvenanceProvider(leadId)),
        onRetry: () => ref.invalidate(leadProvenanceProvider(leadId)),
        builder: (items) {
          if (items.isEmpty) {
            return const _EmptyLine(
              'No provenance recorded for this lead yet.',
            );
          }
          return Column(
            children: [
              for (final item in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.fact_check_outlined),
                  title: Text(Fmt.humanize(item.attribute)),
                  subtitle: Text(
                    [
                      if (item.source != null)
                        'Source: ${Fmt.humanize(item.source)}',
                      if (item.verificationState != null)
                        Fmt.humanize(item.verificationState),
                      if (item.confidence != null)
                        'Confidence ${item.confidence}%',
                      if (item.method != null) Fmt.humanize(item.method),
                      if (item.collectedAt != null)
                        'Collected ${Fmt.dateTime(item.collectedAt)}',
                      if (item.verifiedAt != null)
                        'Verified ${Fmt.dateTime(item.verifiedAt)}',
                      if (item.sourceUrl != null) item.sourceUrl!,
                    ].join(' · '),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------- analysis job detail

/// Opens the detail for one analysis job (`GET /analysis-jobs/{id}`,
/// `ai.analysis.view` — the caller section is already gated on it).
/// Fetched only on tap; a response arriving after the dialog closed
/// is dropped (mounted/generation guard).
Future<void> showAnalysisJobDetail(
  BuildContext context,
  LeadsRepository repository,
  String jobId,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => _AnalysisJobDialog(repository, jobId),
  );
}

class _AnalysisJobDialog extends StatefulWidget {
  const _AnalysisJobDialog(this.repository, this.jobId);
  final LeadsRepository repository;
  final String jobId;

  @override
  State<_AnalysisJobDialog> createState() => _AnalysisJobDialogState();
}

class _AnalysisJobDialogState extends State<_AnalysisJobDialog> {
  AnalysisJob? _job;
  Failure? _failure;
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final result = await widget.repository.analysisJob(widget.jobId);
    // Stale-response guard: drop results for a closed dialog or a
    // superseded load.
    if (!mounted || generation != _generation) return;
    result.fold(
      (job) => setState(() {
        _job = job;
        _failure = null;
      }),
      (failure) => setState(() => _failure = failure),
    );
  }

  @override
  Widget build(BuildContext context) {
    final job = _job;
    return AlertDialog(
      title: const Text('Analysis job'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: _failure != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    NoticeBanner(message: _failure!.message, isError: true),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try again'),
                    ),
                  ],
                )
              : job == null
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(),
                      SizedBox(height: 10),
                      Text('Loading job…'),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DetailRows(
                      rows: [
                        ('Status', Fmt.humanize(job.status)),
                        (
                          'Attempts',
                          job.attempts == null
                              ? null
                              : '${job.attempts} of ${job.maxAttempts ?? '—'}',
                        ),
                        ('Model', job.model),
                        ('Prompt version', job.promptVersion),
                        ('Available', Fmt.dateTime(job.availableAt)),
                        ('Started', Fmt.dateTime(job.startedAt)),
                        ('Finished', Fmt.dateTime(job.finishedAt)),
                        ('Created', Fmt.dateTime(job.createdAt)),
                        ('Updated', Fmt.dateTime(job.updatedAt)),
                        ('Last error', job.lastError),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (job.hasResult) ...[
                      Text(
                        'Result summary',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 6),
                      SelectableText(_resultSummary(job.result)),
                    ] else
                      const _EmptyLine('No result recorded for this job yet.'),
                  ],
                ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

/// Honest, capped summary of the structured result: top-level keys
/// with value kinds, plus a bounded pretty-print. Never an
/// unbounded raw dump.
String _resultSummary(Object? result) {
  const cap = 1600;
  String pretty;
  try {
    pretty = const JsonEncoder.withIndent('  ').convert(result);
  } catch (_) {
    pretty = '$result';
  }
  final truncated = pretty.length > cap;
  final body = truncated ? pretty.substring(0, cap) : pretty;
  final header = switch (result) {
    final Map<dynamic, dynamic> map => 'Fields: ${map.keys.join(', ')}',
    final List<dynamic> list => '${list.length} entries',
    _ => 'Recorded value',
  };
  return truncated
      ? '$header\n\n$body\n… (truncated, ${pretty.length} characters total)'
      : '$header\n\n$body';
}
