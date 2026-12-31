import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_lifecycle.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/duplicate_review_queue.dart';
import 'package:material_ui/material_ui.dart';

/// Lead lifecycle (wave 50): convert to account, generate a
/// message draft, generate a proposal draft (lead detail), plus
/// duplicate-candidate review and CSV import (leads list).
///
/// Permission contract (exact backend RBAC keys): each action is
/// rendered only with its key and fires no request without it;
/// customers hold none of these keys and see/fetch nothing.
/// Generated drafts/proposals await approval and are NEVER sent
/// automatically. Duplicate pairs are decided only in the
/// persisted review queue (human merge/dismiss, wave 77). Lists refresh
/// only after server confirmation; server errors show verbatim.
class LeadLifecycleSections extends ConsumerStatefulWidget {
  const LeadLifecycleSections({
    super.key,
    required this.leadId,
    required this.capabilities,
    this.businessName,
    this.proposedPriceUsd,
  });

  final String leadId;
  final Capabilities capabilities;
  final String? businessName;
  final int? proposedPriceUsd;

  @override
  ConsumerState<LeadLifecycleSections> createState() =>
      _LeadLifecycleSectionsState();
}

class _LeadLifecycleSectionsState extends ConsumerState<LeadLifecycleSections> {
  // Stale-generation guard: a result from a superseded action (or
  // after dispose) never overwrites newer state.
  int _generation = 0;
  String? _outcome;

  bool _isCurrent(int generation) => mounted && generation == _generation;

  Future<void> _convert() async {
    final generation = ++_generation;
    final result = await showConvertLeadDialog(
      context,
      ref.read(leadsRepositoryProvider),
      leadId: widget.leadId,
      businessName: widget.businessName,
      proposedPriceUsd: widget.proposedPriceUsd,
    );
    if (result == null || !mounted || !_isCurrent(generation)) return;
    setState(() {
      _outcome =
          'Converted: account “${result.accountName ?? result.accountId ?? 'created'}”'
          '${result.contactName == null ? '' : ', contact “${result.contactName}”'}'
          ', ${result.contactPointsCopied} contact point(s) copied. '
          'The lead itself is unchanged.';
    });
    showSnack(context, 'Lead converted to an account.');
  }

  Future<void> _generateDraft() async {
    final generation = ++_generation;
    final draft = await showGenerateDraftDialog(
      context,
      ref.read(leadsRepositoryProvider),
      leadId: widget.leadId,
    );
    if (draft == null || !mounted || !_isCurrent(generation)) return;
    setState(() {
      _outcome =
          'Draft generated (${Fmt.humanize(draft.channel)}, '
          '${Fmt.humanize(draft.status)}) — awaiting approval, '
          'not sent.';
    });
    // Refresh the drafts list only when this session may view it;
    // a generate-only session fetches nothing extra.
    if (widget.capabilities.has(Perm.aiDraftsView)) {
      ref.invalidate(leadDraftsProvider(widget.leadId));
    }
    showSnack(context, 'Draft generated — awaiting approval, not sent.');
  }

  Future<void> _generateProposal() async {
    final generation = ++_generation;
    final proposal = await showGenerateProposalDialog(
      context,
      ref.read(leadsRepositoryProvider),
      leadId: widget.leadId,
    );
    if (proposal == null || !mounted || !_isCurrent(generation)) return;
    setState(() {
      _outcome =
          'Proposal “${proposal.title ?? 'Untitled'}” '
          'version ${proposal.version ?? '—'} '
          '(${Fmt.humanize(proposal.status)}) — awaiting approval, '
          'not sent.';
    });
    if (widget.capabilities.has(Perm.proposalsView)) {
      ref.invalidate(leadProposalsProvider(widget.leadId));
    }
    showSnack(context, 'Proposal generated — awaiting approval, not sent.');
  }

  @override
  Widget build(BuildContext context) {
    final caps = widget.capabilities;
    final canConvert = caps.has(Perm.leadsConvert);
    final canDraft = caps.has(Perm.aiDraftsGenerate);
    final canProposal = caps.has(Perm.proposalsCreate);
    if (!canConvert && !canDraft && !canProposal) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        SectionCard(
          title: 'Lead lifecycle',
          subtitle: 'Convert, or generate approval-queue drafts',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (canConvert) ...[
                const Text(
                  'Conversion creates an account from this lead. '
                  'The lead itself is kept unchanged.',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('lead-convert-button'),
                  onPressed: _convert,
                  icon: const Icon(Icons.swap_horiz_outlined),
                  label: const Text('Convert to account'),
                ),
                const SizedBox(height: 16),
              ],
              if (canDraft) ...[
                const Text(
                  'A generated message draft awaits approval — '
                  'it is never sent automatically.',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('lead-generate-draft-button'),
                  onPressed: _generateDraft,
                  icon: const Icon(Icons.drafts_outlined),
                  label: const Text('Generate message draft'),
                ),
                const SizedBox(height: 16),
              ],
              if (canProposal) ...[
                const Text(
                  'A generated proposal is a new draft version '
                  'awaiting approval — it is never sent.',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('lead-generate-proposal-button'),
                  onPressed: _generateProposal,
                  icon: const Icon(Icons.description_outlined),
                  label: const Text('Generate proposal'),
                ),
              ],
              if (_outcome != null) ...[
                const SizedBox(height: 16),
                NoticeBanner(message: _outcome!, isSuccess: true),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ convert

/// Convert dialog: form, then an explicit confirm step, then the
/// server call. Account + optional contact only — opportunity
/// creation needs a pipeline stage and is not offered here.
Future<ConvertedLead?> showConvertLeadDialog(
  BuildContext context,
  LeadsRepository repository, {
  required String leadId,
  String? businessName,
  int? proposedPriceUsd,
}) => showDialog<ConvertedLead>(
  context: context,
  builder: (context) => _ConvertLeadDialog(
    repository: repository,
    leadId: leadId,
    businessName: businessName,
    proposedPriceUsd: proposedPriceUsd,
  ),
);

class _ConvertLeadDialog extends StatefulWidget {
  const _ConvertLeadDialog({
    required this.repository,
    required this.leadId,
    this.businessName,
    this.proposedPriceUsd,
  });
  final LeadsRepository repository;
  final String leadId;
  final String? businessName;
  final int? proposedPriceUsd;

  @override
  State<_ConvertLeadDialog> createState() => _ConvertLeadDialogState();
}

class _ConvertLeadDialogState extends State<_ConvertLeadDialog> {
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  bool _createContact = false;
  bool _confirming = false;
  bool _busy = false;
  String? _error;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  int? get _amount {
    final text = _amountController.text.trim();
    return text.isEmpty ? null : int.tryParse(text);
  }

  bool get _amountValid {
    final text = _amountController.text.trim();
    if (text.isEmpty) return true;
    final value = int.tryParse(text);
    return value != null && value >= 0;
  }

  Future<void> _submit() async {
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repository.convertLead(
      widget.leadId,
      accountName: _nameController.text.trim(),
      amountUsd: _amount,
      createContact: _createContact,
    );
    if (!mounted || generation != _generation) return;
    result.fold(
      (converted) => Navigator.of(context).pop(converted),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final defaultName = widget.businessName;
    return AlertDialog(
      title: Text(
        _confirming ? 'Convert this lead?' : 'Convert lead to account',
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              if (!_confirming) ...[
                TextField(
                  key: const Key('lead-convert-account-name'),
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Account name (optional)',
                    hintText: defaultName == null
                        ? 'Defaults to the lead business name'
                        : 'Defaults to “$defaultName”',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('lead-convert-amount'),
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Amount, whole USD (optional)',
                    hintText: widget.proposedPriceUsd == null
                        ? 'Defaults to the proposed price'
                        : 'Defaults to ${Fmt.moneyUsd(widget.proposedPriceUsd)}',
                    errorText: _amountValid
                        ? null
                        : 'Enter a whole number of USD, 0 or more.',
                  ),
                ),
                SwitchListTile(
                  key: const Key('lead-convert-create-contact'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Also create a contact'),
                  subtitle: const Text(
                    'Copies the lead contact points to the contact.',
                  ),
                  value: _createContact,
                  onChanged: (value) => setState(() => _createContact = value),
                ),
                const Text(
                  'Opportunity creation is not offered here — it '
                  'needs a pipeline stage. Create the opportunity '
                  'from the pipeline after conversion.',
                ),
              ] else
                Text(
                  'Create account '
                  '“${_nameController.text.trim().isEmpty ? (defaultName ?? 'lead business name') : _nameController.text.trim()}”'
                  '${_amount == null ? '' : ' for ${Fmt.moneyUsd(_amount)}'}'
                  '${_createContact ? ', with a contact' : ''}? '
                  'The lead itself is kept unchanged.',
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy
              ? null
              : () => _confirming
                    ? setState(() => _confirming = false)
                    : Navigator.of(context).pop(),
          child: Text(_confirming ? 'Back' : 'Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          key: const Key('lead-convert-submit'),
          onPressed: _busy || !_amountValid
              ? null
              : () => _confirming
                    ? _submit()
                    : setState(() => _confirming = true),
          child: Text(_confirming ? 'Convert' : 'Review conversion'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------- generate draft

const draftChannels = <String>[
  'email',
  'whatsapp',
  'instagram',
  'telegram',
  'sms',
  'other',
];

Future<MessageDraft?> showGenerateDraftDialog(
  BuildContext context,
  LeadsRepository repository, {
  required String leadId,
}) => showDialog<MessageDraft>(
  context: context,
  builder: (context) =>
      _GenerateDraftDialog(repository: repository, leadId: leadId),
);

class _GenerateDraftDialog extends StatefulWidget {
  const _GenerateDraftDialog({required this.repository, required this.leadId});
  final LeadsRepository repository;
  final String leadId;

  @override
  State<_GenerateDraftDialog> createState() => _GenerateDraftDialogState();
}

class _GenerateDraftDialogState extends State<_GenerateDraftDialog> {
  final _toneController = TextEditingController();
  final _instructionsController = TextEditingController();
  String? _channel;
  bool _busy = false;
  String? _error;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _toneController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repository.generateDraft(
      widget.leadId,
      channel: _channel,
      tone: _toneController.text.trim(),
      instructions: _instructionsController.text.trim(),
    );
    if (!mounted || generation != _generation) return;
    result.fold(
      (draft) => Navigator.of(context).pop(draft),
      // 403 for do-not-contact leads shows verbatim.
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Generate message draft'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The draft awaits approval — it is never sent '
                'automatically.',
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<String?>(
                isExpanded: true,
                key: const Key('lead-draft-channel'),
                initialValue: _channel,
                decoration: const InputDecoration(labelText: 'Channel'),
                items: [
                  const DropdownMenuItem<String?>(
                    child: Text('Server default'),
                  ),
                  for (final channel in draftChannels)
                    DropdownMenuItem<String?>(
                      value: channel,
                      child: Text(Fmt.humanize(channel)),
                    ),
                ],
                onChanged: (value) => setState(() => _channel = value),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('lead-draft-tone'),
                controller: _toneController,
                decoration: const InputDecoration(
                  labelText: 'Tone (optional)',
                  hintText: 'e.g. friendly, concise',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('lead-draft-instructions'),
                controller: _instructionsController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Instructions (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          key: const Key('lead-draft-generate-submit'),
          onPressed: _busy ? null : _submit,
          child: const Text('Generate draft'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------- generate proposal

Future<ProposalDraft?> showGenerateProposalDialog(
  BuildContext context,
  LeadsRepository repository, {
  required String leadId,
}) => showDialog<ProposalDraft>(
  context: context,
  builder: (context) =>
      _GenerateProposalDialog(repository: repository, leadId: leadId),
);

class _GenerateProposalDialog extends StatefulWidget {
  const _GenerateProposalDialog({
    required this.repository,
    required this.leadId,
  });
  final LeadsRepository repository;
  final String leadId;

  @override
  State<_GenerateProposalDialog> createState() =>
      _GenerateProposalDialogState();
}

class _GenerateProposalDialogState extends State<_GenerateProposalDialog> {
  final _instructionsController = TextEditingController();
  bool _busy = false;
  String? _error;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repository.generateProposal(
      widget.leadId,
      instructions: _instructionsController.text.trim(),
    );
    if (!mounted || generation != _generation) return;
    result.fold(
      (proposal) => Navigator.of(context).pop(proposal),
      // 422 (no evidence-backed service) shows verbatim.
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Generate proposal'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Creates a new proposal draft version awaiting '
                'approval — it is never sent.',
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const Key('lead-proposal-instructions'),
                controller: _instructionsController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Instructions (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          key: const Key('lead-proposal-generate-submit'),
          onPressed: _busy ? null : _submit,
          child: const Text('Generate proposal'),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------- duplicates

/// Duplicate review dialog: persisted review queue (wave 77,
/// default tab) plus the live candidate scan. Fetches only when
/// opened (the opening button is permission-gated on
/// `leads.duplicates.view`); scan/dismiss/merge render only with
/// `leads.duplicates.manage`, so a manage-only session never
/// opens this dialog and decides nothing blind.
Future<void> showLeadDuplicatesDialog(
  BuildContext context,
  LeadsRepository repository, {
  required bool canOpenLead,
  bool canManage = false,
  DuplicateStepUp? stepUp,
}) => showDialog<void>(
  context: context,
  builder: (context) => _LeadDuplicatesDialog(
    repository: repository,
    canOpenLead: canOpenLead,
    canManage: canManage,
    stepUp: stepUp,
  ),
);

class _LeadDuplicatesDialog extends StatefulWidget {
  const _LeadDuplicatesDialog({
    required this.repository,
    required this.canOpenLead,
    required this.canManage,
    required this.stepUp,
  });
  final LeadsRepository repository;
  final bool canOpenLead;
  final bool canManage;
  final DuplicateStepUp? stepUp;

  @override
  State<_LeadDuplicatesDialog> createState() => _LeadDuplicatesDialogState();
}

class _LeadDuplicatesDialogState extends State<_LeadDuplicatesDialog> {
  static const _pageSize = 50;
  int _limit = _pageSize;
  bool _loading = false;
  bool _candidatesLoaded = false;
  String _tab = 'queue';
  String? _error;
  DuplicateCandidates? _data;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.repository.duplicateCandidates(limit: _limit);
    if (!mounted || generation != _generation) return;
    result.fold(
      (data) => setState(() {
        _loading = false;
        _candidatesLoaded = true;
        _data = data;
      }),
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
    );
  }

  void _openLead(String leadId) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push('/crm/leads/$leadId');
  }

  String _shortId(String? id) {
    if (id == null || id.isEmpty) return 'unknown lead';
    return id.length <= 8 ? id : '${id.substring(0, 8)}…';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return AlertDialog(
      title: const Text('Possible duplicate leads'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<String>(
                key: const Key('lead-duplicates-tabs'),
                segments: const [
                  ButtonSegment(value: 'queue', label: Text('Review queue')),
                  ButtonSegment(value: 'candidates', label: Text('Candidates')),
                ],
                selected: {_tab},
                onSelectionChanged: (selection) {
                  setState(() => _tab = selection.first);
                  if (_tab == 'candidates' && !_candidatesLoaded) _load();
                },
              ),
              const SizedBox(height: 12),
              if (_tab == 'queue')
                DuplicateReviewQueueSection(
                  repository: widget.repository,
                  canManage: widget.canManage,
                  stepUp: widget.stepUp,
                  canOpenLead: widget.canOpenLead,
                  onOpenLead: _openLead,
                )
              else ...[
                const NoticeBanner(
                  message:
                      'Live candidates — never merged automatically. '
                      'Decide pairs in the review queue tab.',
                ),
                const SizedBox(height: 12),
                if (_loading) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 10),
                  const Text('Loading…'),
                ] else if (_error != null) ...[
                  NoticeBanner(message: _error!, isError: true),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again'),
                  ),
                ] else if (data != null) ...[
                  Text(
                    '${data.items.length} of ${data.total} candidate '
                    'pair(s)'
                    '${data.leadsScanned == null ? '' : ' · scanned '
                              '${data.leadsScanned} of '
                              '${data.leadsTotal ?? data.leadsScanned} leads'}',
                  ),
                  if (data.truncated) ...[
                    const SizedBox(height: 8),
                    const NoticeBanner(
                      message:
                          'The scan hit its server cap, so older '
                          'leads were not checked.',
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (data.items.isEmpty)
                    const Text('No duplicate candidates found.'),
                  for (final pair in data.items) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.copy_all_outlined),
                      title: Text(
                        '${_shortId(pair.leadId)} ↔ '
                        '${_shortId(pair.duplicateLeadId)}',
                      ),
                      subtitle: SelectableText(
                        [
                          if (pair.matchReasons.isNotEmpty)
                            pair.matchReasons.map(Fmt.humanize).join(', '),
                          '${pair.leadId ?? ''}\n'
                              '${pair.duplicateLeadId ?? ''}',
                        ].join('\n'),
                      ),
                      trailing: pair.score == null
                          ? null
                          : StatusChip(status: '${pair.score}'),
                    ),
                    if (widget.canOpenLead)
                      Padding(
                        padding: const EdgeInsets.only(left: 40, bottom: 8),
                        child: Wrap(
                          spacing: 8,
                          children: [
                            if (pair.leadId != null)
                              TextButton(
                                onPressed: () => _openLead(pair.leadId!),
                                child: Text('Open ${_shortId(pair.leadId)}'),
                              ),
                            if (pair.duplicateLeadId != null)
                              TextButton(
                                onPressed: () =>
                                    _openLead(pair.duplicateLeadId!),
                                child: Text(
                                  'Open ${_shortId(pair.duplicateLeadId)}',
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                  if (data.items.length < data.total) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('lead-duplicates-load-more'),
                      onPressed: () {
                        _limit += _pageSize;
                        _load();
                      },
                      icon: const Icon(Icons.expand_more),
                      label: const Text('Load more'),
                    ),
                  ],
                  if (data.basis != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      data.basis!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ],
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

// --------------------------------------------------------------- import

/// Supported CSV headers, verbatim from the backend contract.
/// `business_name` is required; the rest are optional.
const leadImportHeaders =
    'business_name (required), segment, place_id, category, '
    'industry_group, tier, country_code, city, address, phone, '
    'phone_type, website_url, website_status, rating, '
    'review_count, instagram, facebook, email, telegram, '
    'success_probability, contactability, priority_rank, '
    'proposed_package, proposed_price_usd, notes, source';

/// Paste-CSV import dialog: paste, confirm, then the verbatim
/// server report. Paste is deliberate — no file permission, works
/// identically on Android/iOS/Windows. [onImported] fires only
/// after the server confirms, so the list refreshes then.
Future<void> showLeadImportDialog(
  BuildContext context,
  LeadsRepository repository, {
  required VoidCallback onImported,
}) => showDialog<void>(
  context: context,
  builder: (context) =>
      _LeadImportDialog(repository: repository, onImported: onImported),
);

enum _ImportStep { paste, confirm, report }

class _LeadImportDialog extends StatefulWidget {
  const _LeadImportDialog({required this.repository, required this.onImported});
  final LeadsRepository repository;
  final VoidCallback onImported;

  @override
  State<_LeadImportDialog> createState() => _LeadImportDialogState();
}

class _LeadImportDialogState extends State<_LeadImportDialog> {
  final _csvController = TextEditingController();
  _ImportStep _step = _ImportStep.paste;
  bool _busy = false;
  String? _error;
  CsvImportReport? _report;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _csvController.dispose();
    super.dispose();
  }

  int get _dataRows {
    final lines = _csvController.text
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .length;
    return lines <= 1 ? 0 : lines - 1;
  }

  Future<void> _submit() async {
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repository.importLeadsCsv(_csvController.text);
    if (!mounted || generation != _generation) return;
    result.fold(
      (report) {
        setState(() {
          _busy = false;
          _report = report;
          _step = _ImportStep.report;
        });
        widget.onImported();
      },
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return AlertDialog(
      title: const Text('Import leads from CSV'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              switch (_step) {
                _ImportStep.paste => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Paste CSV with a header row. Valid rows '
                      'import even when others fail; duplicates '
                      'are skipped, never overwritten.',
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      'Supported headers: $leadImportHeaders',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('lead-import-csv'),
                      controller: _csvController,
                      maxLines: 10,
                      minLines: 5,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'CSV',
                        hintText: 'business_name,city\nExample Bakery,Berlin',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
                _ImportStep.confirm => Text(
                  'Import $_dataRows data row(s)? Duplicates are '
                  'skipped, never overwritten, and rows with '
                  'errors are reported back without blocking the '
                  'valid rows.',
                ),
                _ImportStep.report when report != null => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NoticeBanner(
                      message:
                          'Created ${report.created} lead(s), '
                          'skipped ${report.skippedDuplicates} '
                          'duplicate(s), ${report.errors.length} '
                          'row error(s).',
                      isSuccess: report.errors.isEmpty,
                    ),
                    if (report.errors.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      for (final error in report.errors)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: const Icon(Icons.error_outline),
                          title: Text(
                            'Row ${error.row ?? '—'}: '
                            '${error.message ?? 'Unknown error'}',
                          ),
                        ),
                    ],
                  ],
                ),
                _ImportStep.report => const Text('No report returned.'),
              },
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy
              ? null
              : () => switch (_step) {
                  _ImportStep.confirm => setState(
                    () => _step = _ImportStep.paste,
                  ),
                  _ => Navigator.of(context).pop(),
                },
          child: Text(switch (_step) {
            _ImportStep.paste => 'Cancel',
            _ImportStep.confirm => 'Back',
            _ImportStep.report => 'Done',
          }),
        ),
        if (_step != _ImportStep.report) ...[
          const SizedBox(width: 12),
          FilledButton(
            key: const Key('lead-import-submit'),
            onPressed: _busy || _csvController.text.trim().isEmpty
                ? null
                : () => _step == _ImportStep.paste
                      ? setState(() => _step = _ImportStep.confirm)
                      : _submit(),
            child: Text(
              _step == _ImportStep.paste ? 'Review import' : 'Import',
            ),
          ),
        ],
      ],
    );
  }
}
