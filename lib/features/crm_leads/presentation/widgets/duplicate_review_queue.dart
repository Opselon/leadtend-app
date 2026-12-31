import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_lifecycle.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:material_ui/material_ui.dart';

/// Step-up proof callback (`POST /auth/step-up` via the profile
/// repository). The proof is sent once and never stored.
typedef DuplicateStepUp = Future<Result<void>> Function({
  String? password,
  String? code,
});

/// Persisted duplicate-review queue (wave 77).
///
/// Rendered only with `leads.duplicates.view` (the parent gates
/// it); a manage-only session never reaches this widget, so it
/// fetches nothing and cannot decide blind. Scan/dismiss/merge
/// render only with `leads.duplicates.manage`. Merge is
/// destructive and human-confirmed: the dialog names both
/// records and the survivor, a fresh step-up is prompted on
/// `step_up_required` and retried once, and the queue refreshes
/// only after server confirmation. Server refusals show
/// verbatim; an ambiguous failure reloads the queue and a failed
/// refresh marks the data stale and disables decisions. Staff
/// lead data is live-only, never cached.
class DuplicateReviewQueueSection extends StatefulWidget {
  const DuplicateReviewQueueSection({
    super.key,
    required this.repository,
    required this.canManage,
    this.stepUp,
    this.canOpenLead = false,
    this.onOpenLead,
  });

  final LeadsRepository repository;
  final bool canManage;
  final DuplicateStepUp? stepUp;
  final bool canOpenLead;
  final void Function(String leadId)? onOpenLead;

  @override
  State<DuplicateReviewQueueSection> createState() =>
      _DuplicateReviewQueueSectionState();
}

class _DuplicateReviewQueueSectionState
    extends State<DuplicateReviewQueueSection> {
  static const _pageSize = 50;
  static const _maxLimit = 200;
  int _limit = _pageSize;
  String _status = 'pending';
  bool _loading = true;
  bool _busy = false;
  bool _stale = false;
  String? _error;
  DuplicateReviewQueue? _data;
  DuplicateScanResult? _lastScan;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  Future<void> _load({int? limit, String? status}) async {
    final generation = ++_generation;
    final targetLimit = limit ?? _limit;
    final targetStatus = status ?? _status;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.repository.duplicateReviews(
      status: targetStatus,
      limit: targetLimit,
    );
    if (!mounted || generation != _generation) return;
    result.fold(
      (data) => setState(() {
        _loading = false;
        _stale = false;
        _limit = targetLimit;
        _status = targetStatus;
        _data = data;
      }),
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
        // Keep showing the last server-confirmed queue, but mark
        // it stale so no decision is taken on old data.
        if (_data != null) _stale = true;
      }),
    );
  }

  bool get _decisionsEnabled =>
      widget.canManage && !_busy && !_loading && !_stale;

  Future<void> _scan() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repository.scanDuplicates();
    if (!mounted) return;
    await result.fold(
      (scan) async {
        setState(() {
          _busy = false;
          _lastScan = scan;
        });
        showSnack(
          context,
          'Scan complete: ${scan.newPairs ?? 0} new pair(s), '
          '${scan.refreshedPairs ?? 0} refreshed.',
        );
        await _load(status: 'pending');
      },
      (failure) async {
        setState(() => _busy = false);
        showSnack(context, failure.message);
        if (_isAmbiguous(failure)) await _load();
      },
    );
  }

  bool _isAmbiguous(Failure failure) =>
      failure is NetworkFailure ||
      failure is ServerFailure ||
      failure is UnknownFailure;

  Future<void> _dismiss(DuplicateReview review) async {
    final note = await showDialog<String?>(
      context: context,
      builder: (_) => _DismissDialog(review: review),
    );
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    final result = await widget.repository.dismissDuplicate(
      review.id!,
      note: note.isEmpty ? null : note,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    await result.fold(
      (_) async {
        showSnack(context, 'Pair dismissed as not duplicates.');
        await _load();
      },
      (failure) async {
        showSnack(context, failure.message);
        // 409 (already decided) and ambiguous failures both mean
        // the on-screen queue may be wrong: reload it.
        await _load();
      },
    );
  }

  Future<void> _merge(DuplicateReview review) async {
    final keepId = await showDialog<String>(
      context: context,
      builder: (_) => _MergeDialog(review: review),
    );
    if (keepId == null || !mounted) return;
    setState(() => _busy = true);
    var result = await widget.repository.mergeDuplicate(
      review.id!,
      keepLeadId: keepId,
    );
    if (result.failureOrNull?.code == 'step_up_required' && mounted) {
      if (await _promptStepUp()) {
        result = await widget.repository.mergeDuplicate(
          review.id!,
          keepLeadId: keepId,
        );
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await result.fold(
      (decision) async {
        final moved = decision.moved.entries
            .map((e) => '${Fmt.humanize(e.key)}: ${e.value}')
            .join(', ');
        showSnack(
          context,
          'Merged. The other lead is in trash with merge '
          'provenance.${moved.isEmpty ? '' : ' Moved: $moved.'}',
        );
        await _load();
      },
      (failure) async {
        showSnack(context, failure.message);
        await _load();
      },
    );
  }

  Future<bool> _promptStepUp() async {
    final stepUp = widget.stepUp;
    if (stepUp == null) return false;
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => const _StepUpDialog(),
    );
    if (proof == null || !mounted) return false;
    final result = await stepUp(password: proof.password, code: proof.code);
    if (!mounted) return false;
    return result.fold((_) => true, (failure) {
      showSnack(context, failure.message);
      return false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const NoticeBanner(
          message:
              'Persisted review queue — pairs are decided by a '
              'human only and never auto-merged. A decided pair '
              'is never resurrected by a rescan.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<String>(
              key: const Key('duplicate-review-status'),
              segments: const [
                ButtonSegment(value: 'pending', label: Text('Pending')),
                ButtonSegment(value: 'merged', label: Text('Merged')),
                ButtonSegment(value: 'dismissed', label: Text('Dismissed')),
              ],
              selected: {_status},
              onSelectionChanged: (_busy || _loading)
                  ? null
                  : (selection) => _load(status: selection.first),
            ),
            if (widget.canManage)
              OutlinedButton.icon(
                key: const Key('duplicate-review-scan'),
                onPressed: (_busy || _loading) ? null : _scan,
                icon: const Icon(Icons.radar_outlined),
                label: const Text('Scan for duplicates'),
              ),
            IconButton(
              key: const Key('duplicate-review-refresh'),
              tooltip: 'Refresh queue',
              onPressed: (_busy || _loading) ? null : () => _load(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (_lastScan != null) ...[
          const SizedBox(height: 10),
          Text(
            'Last scan: ${_lastScan!.leadsScanned ?? '—'} of '
            '${_lastScan!.leadsTotal ?? '—'} leads, '
            '${_lastScan!.candidatesFound ?? '—'} candidate(s), '
            '${_lastScan!.alreadyDecidedPairs ?? '—'} already decided.',
          ),
          if (_lastScan!.truncated) ...[
            const SizedBox(height: 8),
            const NoticeBanner(
              message:
                  'The scan hit its server cap (2000 leads), so '
                  'older leads were not checked.',
            ),
          ],
        ],
        const SizedBox(height: 12),
        if (_loading && data == null) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 10),
          const Text('Loading review queue…'),
        ] else if (_error != null && data == null) ...[
          NoticeBanner(message: _error!, isError: true),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _load(),
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ] else if (data != null) ...[
          if (_stale) ...[
            NoticeBanner(
              message:
                  'Refresh failed${_error == null ? '' : ': $_error'} '
                  '— showing stale data; decisions are disabled '
                  'until a refresh succeeds.',
              isError: true,
            ),
            const SizedBox(height: 10),
          ],
          _qualityLine(data.quality),
          const SizedBox(height: 8),
          if (data.items.isEmpty)
            Text(
              _status == 'pending'
                  ? 'No pending duplicate pairs. Run a scan to '
                        'check live leads.'
                  : 'No $_status duplicate pairs.',
            ),
          for (final review in data.items) ...[
            _reviewCard(review),
            const SizedBox(height: 10),
          ],
          if (data.items.length >= _limit && _limit < _maxLimit) ...[
            OutlinedButton.icon(
              key: const Key('duplicate-review-load-more'),
              onPressed: (_busy || _loading)
                  ? null
                  : () => _load(limit: _limit + _pageSize),
              icon: const Icon(Icons.expand_more),
              label: const Text('Load more'),
            ),
          ],
          if (data.quality.basis != null) ...[
            const SizedBox(height: 12),
            Text(
              data.quality.basis!,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ],
    );
  }

  Widget _qualityLine(DuplicateQuality quality) {
    final precision = quality.precision;
    return Text(
      'Pending ${quality.pending ?? '—'} · merged '
      '${quality.merged ?? '—'} · dismissed '
      '${quality.dismissed ?? '—'} · precision '
      '${precision == null ? 'unknown (no human decision yet)' : '${(precision * 100).toStringAsFixed(0)}%'}',
    );
  }

  Widget _reviewCard(DuplicateReview review) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Icons.copy_all_outlined, size: 18),
                Text(
                  'Score ${review.score ?? '—'}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                StatusChip(status: review.status ?? 'unknown'),
                if (review.seenCount != null) Text('seen ${review.seenCount}×'),
              ],
            ),
            if (review.matchReasons.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(review.matchReasons.map(Fmt.humanize).join(', ')),
            ],
            const SizedBox(height: 8),
            _leadLine('A', review.leadA),
            const SizedBox(height: 4),
            _leadLine('B', review.leadB),
            if (review.decisionNote != null) ...[
              const SizedBox(height: 6),
              Text('Decision note: ${review.decisionNote}'),
            ],
            if (review.isPending && widget.canManage) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: Key('duplicate-review-merge-${review.id}'),
                    onPressed: _decisionsEnabled && review.id != null
                        ? () => _merge(review)
                        : null,
                    icon: const Icon(Icons.merge_outlined),
                    label: const Text('Merge…'),
                  ),
                  OutlinedButton.icon(
                    key: Key('duplicate-review-dismiss-${review.id}'),
                    onPressed: _decisionsEnabled && review.id != null
                        ? () => _dismiss(review)
                        : null,
                    icon: const Icon(Icons.not_interested_outlined),
                    label: const Text('Not duplicates…'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _leadLine(String label, DuplicateReviewLead lead) {
    final details = [
      if (lead.city != null) lead.city!,
      if (lead.countryCode != null) lead.countryCode!,
      if (lead.category != null) lead.category!,
      if (lead.phone != null) lead.phone!,
      if (lead.websiteUrl != null) lead.websiteUrl!,
      if (lead.status != null) 'status ${lead.status}',
      if (lead.inTrash) 'in trash',
    ].join(' · ');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SelectableText(
            '$label: ${lead.businessName ?? 'Unnamed lead'}'
            '${details.isEmpty ? '' : '\n$details'}'
            '${lead.id == null ? '' : '\n${lead.id}'}',
          ),
        ),
        if (widget.canOpenLead && lead.id != null && widget.onOpenLead != null)
          TextButton(
            onPressed: () => widget.onOpenLead!(lead.id!),
            child: const Text('Open'),
          ),
      ],
    );
  }
}

class _DismissDialog extends StatefulWidget {
  const _DismissDialog({required this.review});
  final DuplicateReview review;

  @override
  State<_DismissDialog> createState() => _DismissDialogState();
}

class _DismissDialogState extends State<_DismissDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    return AlertDialog(
      title: const Text('Dismiss as not duplicates?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '“${review.leadA.businessName ?? 'Unnamed lead'}” and '
              '“${review.leadB.businessName ?? 'Unnamed lead'}” will '
              'be recorded as not duplicates. A rescan will not '
              'bring this pair back.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('duplicate-dismiss-note'),
              controller: _note,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Decision note (optional)',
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
        FilledButton(
          key: const Key('duplicate-dismiss-confirm'),
          onPressed: () => Navigator.of(context).pop(_note.text.trim()),
          child: const Text('Dismiss pair'),
        ),
      ],
    );
  }
}

class _MergeDialog extends StatefulWidget {
  const _MergeDialog({required this.review});
  final DuplicateReview review;

  @override
  State<_MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends State<_MergeDialog> {
  String? _keepId;

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    final keep = _keepId == review.leadA.id
        ? review.leadA
        : _keepId == review.leadB.id
        ? review.leadB
        : null;
    final loser = keep == null
        ? null
        : identical(keep, review.leadA)
        ? review.leadB
        : review.leadA;
    return AlertDialog(
      title: const Text('Merge duplicate leads?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choose the record that survives. Empty fields on '
              'the survivor are filled from the other record, its '
              'activities, tasks, contact points and tags move '
              'over, and the other record goes to trash with '
              'merge provenance (restorable). This needs a fresh '
              'confirmation of your identity.',
            ),
            const SizedBox(height: 12),
            RadioGroup<String>(
              groupValue: _keepId,
              onChanged: (value) => setState(() => _keepId = value),
              child: Column(
                children: [
                  RadioListTile<String>(
                    key: const Key('duplicate-merge-keep-a'),
                    value: review.leadA.id ?? '',
                    title: Text(
                      'Keep A: '
                      '${review.leadA.businessName ?? 'Unnamed lead'}',
                    ),
                    subtitle: Text(_subtitle(review.leadA)),
                  ),
                  RadioListTile<String>(
                    key: const Key('duplicate-merge-keep-b'),
                    value: review.leadB.id ?? '',
                    title: Text(
                      'Keep B: '
                      '${review.leadB.businessName ?? 'Unnamed lead'}',
                    ),
                    subtitle: Text(_subtitle(review.leadB)),
                  ),
                ],
              ),
            ),
            if (keep != null && loser != null) ...[
              const SizedBox(height: 8),
              NoticeBanner(
                message:
                    'Survivor: ${keep.businessName ?? 'Unnamed lead'} '
                    '(${keep.id}). '
                    '${loser.businessName ?? 'Unnamed lead'} '
                    '(${loser.id}) will move to trash.',
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('duplicate-merge-confirm'),
          onPressed: (_keepId == null || _keepId!.isEmpty)
              ? null
              : () => Navigator.of(context).pop(_keepId),
          child: const Text('Merge leads'),
        ),
      ],
    );
  }

  String _subtitle(DuplicateReviewLead lead) => [
    if (lead.city != null) lead.city!,
    if (lead.countryCode != null) lead.countryCode!,
    if (lead.phone != null) lead.phone!,
    if (lead.websiteUrl != null) lead.websiteUrl!,
    if (lead.id != null) lead.id!,
  ].join(' · ');
}

class _StepUpDialog extends StatefulWidget {
  const _StepUpDialog();

  @override
  State<_StepUpDialog> createState() => _StepUpDialogState();
}

class _StepUpDialogState extends State<_StepUpDialog> {
  final _password = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm it is you'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Merging needs a fresh confirmation. Enter your '
            'password or your authenticator code.',
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('duplicate-stepup-password'),
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('duplicate-stepup-code'),
            controller: _code,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            decoration: const InputDecoration(labelText: 'Authenticator code'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('duplicate-stepup-confirm'),
          onPressed: () => Navigator.pop(context, (
            password: _password.text.isEmpty ? null : _password.text,
            code: _code.text.trim().isEmpty ? null : _code.text.trim(),
          )),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}
