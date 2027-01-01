import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';
import 'package:leadtend_app/features/crm_growth/domain/usecases/growth_usecases.dart';
import 'package:leadtend_app/features/crm_growth/presentation/controllers/growth_controller.dart';
import 'package:leadtend_app/features/crm_growth/presentation/widgets/growth_dialogs.dart';
import 'package:material_ui/material_ui.dart' hide Page;

/// One contact submission with triage actions. Actions render only
/// with contact_submissions.manage and only in states the backend
/// accepts (archived cannot be marked read or converted; converted
/// cannot convert again) — the server still enforces every rule.
class SubmissionDetailPage extends ConsumerStatefulWidget {
  const SubmissionDetailPage({required this.submissionId, super.key});
  final String submissionId;

  @override
  ConsumerState<SubmissionDetailPage> createState() =>
      _SubmissionDetailPageState();
}

class _SubmissionDetailPageState extends ConsumerState<SubmissionDetailPage> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.contactSubmissionsView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message: 'Your role does not include contact triage.',
      );
    }
    final async = ref.watch(submissionDetailProvider(widget.submissionId));
    return async.when(
      loading: () => const LoadingState(label: 'Loading submission…'),
      error: (error, _) => ErrorState(
        failure: growthFailure(error),
        onRetry: () =>
            ref.invalidate(submissionDetailProvider(widget.submissionId)),
      ),
      data: (item) {
        final canManage = caps.has(Perm.contactSubmissionsManage);
        return PageBody(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              PageHeader(
                title: item.name,
                subtitle: item.email,
                actions: [StatusChip(status: item.status)],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionCard(
                      title: 'Message',
                      child: SelectableText(item.message),
                    ),
                    const SizedBox(height: 16),
                    SectionCard(
                      title: 'Details',
                      child: DetailRows(
                        rows: [
                          ('Company', item.company),
                          (
                            'Service interest',
                            item.serviceInterest == null
                                ? null
                                : Fmt.humanize(item.serviceInterest),
                          ),
                          ('Source page', item.sourcePage),
                          ('Received', Fmt.dateTime(item.createdAt)),
                          ('Consent given', Fmt.dateTime(item.consentGivenAt)),
                          (
                            'Read',
                            item.readAt == null
                                ? null
                                : Fmt.dateTime(item.readAt),
                          ),
                          (
                            'Archived',
                            item.archivedAt == null
                                ? null
                                : Fmt.dateTime(item.archivedAt),
                          ),
                          (
                            'Converted',
                            item.convertedAt == null
                                ? null
                                : Fmt.dateTime(item.convertedAt),
                          ),
                        ],
                      ),
                    ),
                    if (item.isConverted) ...[
                      const SizedBox(height: 16),
                      const NoticeBanner(
                        message:
                            'Converted to a lead. Open it from Leads '
                            'to continue the conversation.',
                        isSuccess: true,
                      ),
                      if (caps.has(Perm.leadsView)) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () =>
                              context.go('/crm/leads/${item.convertedLeadId}'),
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('Open lead'),
                        ),
                      ],
                    ],
                    if (canManage && !item.isArchived) ...[
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          if (item.isNew)
                            FilledButton.icon(
                              onPressed: _busy ? null : () => _markRead(item),
                              icon: const Icon(Icons.mark_email_read_outlined),
                              label: const Text('Mark read'),
                            ),
                          if (!item.isConverted)
                            FilledButton.icon(
                              onPressed: _busy ? null : () => _convert(item),
                              icon: const Icon(Icons.person_add_alt_outlined),
                              label: const Text('Convert to lead'),
                            ),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : () => _archive(item),
                            icon: const Icon(Icons.archive_outlined),
                            label: const Text('Archive'),
                          ),
                        ],
                      ),
                    ],
                    if (!canManage) ...[
                      const SizedBox(height: 16),
                      const NoticeBanner(
                        message:
                            'You can view this submission. Marking '
                            'read, archiving and converting need the '
                            'contact triage manage permission.',
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _refresh() {
    ref.invalidate(submissionDetailProvider(widget.submissionId));
    ref.invalidate(submissionsProvider);
  }

  Future<void> _markRead(ContactSubmission item) async {
    setState(() => _busy = true);
    final result = await ref
        .read(growthRepositoryProvider)
        .markSubmissionRead(item.id);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      _refresh();
      showSnack(context, 'Marked read.');
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _archive(ContactSubmission item) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Archive submission?',
      message:
          'The submission from ${item.name} will be archived. '
          'Archived submissions cannot be converted.',
      confirmLabel: 'Archive',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(growthRepositoryProvider)
        .archiveSubmission(item.id);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      _refresh();
      showSnack(context, 'Submission archived.');
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _convert(ContactSubmission item) async {
    ConvertResult? converted;
    final done = await showConvertForm(
      context,
      submission: item,
      onSubmit: (draft) async {
        final result = await ref
            .read(growthRepositoryProvider)
            .convertSubmission(item.id, draft);
        converted = result.valueOrNull;
        return result.failureOrNull;
      },
    );
    if (done && mounted) {
      _refresh();
      final lead = converted;
      showSnack(
        context,
        lead == null || lead.leadName.isEmpty
            ? 'Converted to a lead.'
            : 'Converted to lead “${lead.leadName}”.',
      );
    }
  }
}

/// One saved segment: definition, matching-lead preview with real
/// pagination, edit/delete. Preview requires segments.execute (and
/// leads.view server-side); without it the definition still shows
/// with an honest permission note instead of a fake count.
class SegmentDetailPage extends ConsumerStatefulWidget {
  const SegmentDetailPage({required this.segmentId, super.key});
  final String segmentId;

  @override
  ConsumerState<SegmentDetailPage> createState() => _SegmentDetailPageState();
}

class _SegmentDetailPageState extends ConsumerState<SegmentDetailPage> {
  List<SegmentLead> _leads = const [];
  int _total = 0;
  bool _previewLoaded = false;
  bool _previewBusy = false;
  String? _previewError;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.segmentsView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message: 'Your role does not include saved segments.',
      );
    }
    final async = ref.watch(segmentDetailProvider(widget.segmentId));
    return async.when(
      loading: () => const LoadingState(label: 'Loading segment…'),
      error: (error, _) => ErrorState(
        failure: growthFailure(error),
        onRetry: () => ref.invalidate(segmentDetailProvider(widget.segmentId)),
      ),
      data: (segment) {
        final labels = segmentFilterLabels(segment.definition);
        final canExecute =
            caps.has(Perm.segmentsExecute) && caps.has(Perm.leadsView);
        final canManage = caps.has(Perm.segmentsManage);
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: PageBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PageHeader(
                      title: segment.name,
                      subtitle: 'Saved lead segment',
                      actions: [
                        if (canManage)
                          OutlinedButton.icon(
                            onPressed: () => _edit(segment),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit'),
                          ),
                        if (canManage)
                          OutlinedButton.icon(
                            onPressed: () => _delete(segment),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Delete'),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SectionCard(
                            title: 'Filters',
                            subtitle:
                                'Set filters are combined (AND) by '
                                'the server.',
                            child: labels.isEmpty
                                ? const Text(
                                    'No filters set — this segment '
                                    'matches all leads in scope.',
                                  )
                                : Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final label in labels)
                                        Chip(label: Text(label)),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 16),
                          if (!canExecute)
                            const NoticeBanner(
                              message:
                                  'Previewing matching leads needs '
                                  'the segments execute permission '
                                  '(and leads view). The definition '
                                  'above is still yours to review.',
                            )
                          else
                            // Wrap, not Row: the preview button label
                            // outgrows a narrow phone at large text
                            // sizes and overflowed the row.
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                FilledButton.icon(
                                  onPressed: _previewBusy
                                      ? null
                                      : _loadFirstPage,
                                  icon: const Icon(Icons.play_arrow_outlined),
                                  label: Text(
                                    _previewLoaded
                                        ? 'Refresh preview'
                                        : 'Preview matching leads',
                                  ),
                                ),
                                if (_previewBusy)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                              ],
                            ),
                          if (_previewError != null) ...[
                            const SizedBox(height: 12),
                            NoticeBanner(
                              message: _previewError!,
                              isError: true,
                            ),
                          ],
                          if (_previewLoaded && _previewError == null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _leads.length < _total
                                  ? 'Showing ${_leads.length} of '
                                        '$_total matching leads'
                                  : '$_total matching leads',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_previewLoaded && _leads.isEmpty && _previewError == null)
              const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.search_off_outlined,
                  title: 'No matching leads',
                  message:
                      'No leads in your scope match this segment '
                      'right now. Loosen a filter and preview again.',
                ),
              ),
            SliverList.builder(
              itemCount: _leads.length,
              itemBuilder: (context, index) {
                final lead = _leads[index];
                final subtitle = [
                  if (lead.category != null) lead.category!,
                  if (lead.city != null) lead.city!,
                  if (lead.countryCode != null) lead.countryCode!,
                  if (lead.rating != null)
                    '★ ${lead.rating!.toStringAsFixed(1)}'
                        '${lead.reviewCount == null ? '' : ' (${lead.reviewCount})'}',
                ].join(' · ');
                return ListTile(
                  minTileHeight: 56,
                  leading: CircleAvatar(
                    child: Text(Fmt.initials(lead.businessName)),
                  ),
                  title: Text(lead.businessName),
                  subtitle: subtitle.isEmpty ? null : Text(subtitle),
                  trailing: lead.status == null
                      ? const Icon(Icons.chevron_right)
                      : StatusChip(status: lead.status),
                  onTap: caps.has(Perm.leadsView)
                      ? () => context.go('/crm/leads/${lead.id}')
                      : null,
                );
              },
            ),
            if (_previewLoaded && _leads.length < _total)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  child: OutlinedButton.icon(
                    onPressed: _previewBusy ? null : _loadNextPage,
                    icon: const Icon(Icons.expand_more),
                    label: const Text('Load more leads'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _loadFirstPage() async {
    setState(() {
      _previewBusy = true;
      _previewError = null;
    });
    final result = await ref
        .read(growthRepositoryProvider)
        .executeSegment(widget.segmentId);
    if (!mounted) return;
    setState(() => _previewBusy = false);
    result.fold(
      (Page<SegmentLead> page) => setState(() {
        _leads = page.items;
        _total = page.total;
        _previewLoaded = true;
      }),
      (failure) => setState(() {
        _previewLoaded = true;
        _previewError = failure.message;
      }),
    );
  }

  /// Subsequent pages use apply (pagination in body) — same server
  /// semantics as execute, documented in the repository port.
  Future<void> _loadNextPage() async {
    setState(() {
      _previewBusy = true;
      _previewError = null;
    });
    final result = await ref
        .read(growthRepositoryProvider)
        .applySegment(widget.segmentId, offset: _leads.length);
    if (!mounted) return;
    setState(() => _previewBusy = false);
    result.fold(
      (Page<SegmentLead> page) => setState(() {
        _leads = [..._leads, ...page.items];
        _total = page.total;
      }),
      (failure) => setState(() => _previewError = failure.message),
    );
  }

  Future<void> _edit(SavedSegment segment) async {
    final saved = await showSegmentForm(
      context,
      existing: segment,
      onSubmit: (draft) async {
        final result = await ref
            .read(growthRepositoryProvider)
            .updateSegment(segment.id, draft);
        return result.failureOrNull;
      },
    );
    if (saved && mounted) {
      ref.invalidate(segmentDetailProvider(widget.segmentId));
      ref.invalidate(segmentsProvider);
      setState(() {
        _previewLoaded = false;
        _leads = const [];
        _total = 0;
      });
      showSnack(context, 'Segment saved. Preview again to see matches.');
    }
  }

  Future<void> _delete(SavedSegment segment) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete segment?',
      message:
          '“${segment.name}” will be removed. Leads are not '
          'affected. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final result = await ref
        .read(growthRepositoryProvider)
        .deleteSegment(segment.id);
    if (!mounted) return;
    result.fold((_) {
      ref.invalidate(segmentsProvider);
      showSnack(context, 'Segment deleted.');
      context.go('/crm/growth');
    }, (failure) => showSnack(context, failure.message));
  }
}
