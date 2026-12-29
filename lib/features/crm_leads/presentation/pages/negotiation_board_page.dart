import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:material_ui/material_ui.dart';

/// Negotiation board (wave 47): staff pipeline view over
/// `GET /negotiation/board` (`negotiation.view`). Stage chips carry
/// the server's unfiltered per-stage counts; the list is one
/// filtered page at a time with load-more. Sessions without the
/// permission fetch nothing. Opening a lead additionally needs
/// `leads.view` — without it entries are read-only rows.
class NegotiationBoardPage extends ConsumerStatefulWidget {
  const NegotiationBoardPage({super.key});

  @override
  ConsumerState<NegotiationBoardPage> createState() =>
      _NegotiationBoardPageState();
}

class _NegotiationBoardPageState extends ConsumerState<NegotiationBoardPage> {
  String? _stage;
  List<NegotiationBoardEntry> _items = const [];
  List<NegotiationStageCount> _stageCounts = const [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Failure? _error;
  bool _started = false;

  /// Stale-response guard: bumped on every filter change/refresh; a
  /// response captured under an older generation is dropped.
  int _generation = 0;

  Future<void> _load(String? stage) async {
    final generation = ++_generation;
    setState(() {
      _stage = stage;
      _items = const [];
      _total = 0;
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    final result = await ref
        .read(leadsRepositoryProvider)
        .negotiationBoard(stage: stage);
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      result.fold((board) {
        _items = board.items;
        _total = board.total;
        _stageCounts = board.stageCounts;
      }, (failure) => _error = failure);
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading) return;
    final generation = _generation;
    setState(() => _loadingMore = true);
    final result = await ref
        .read(leadsRepositoryProvider)
        .negotiationBoard(stage: _stage, offset: _items.length);
    if (!mounted || generation != _generation) return;
    setState(() {
      _loadingMore = false;
      result.fold((board) {
        _items = [..._items, ...board.items];
        _total = board.total;
        _stageCounts = board.stageCounts;
      }, (failure) => showSnack(context, failure.message));
    });
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.negotiationView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include negotiation. '
            'Ask a workspace admin if you need board access.',
      );
    }
    if (!_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load(null);
      });
    }
    final canOpenLead = caps.has(Perm.leadsView);
    final allTotal = _stageCounts.fold(0, (sum, e) => sum + e.count);
    return RefreshIndicator(
      onRefresh: () => _load(_stage),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PageHeader(
                    title: 'Negotiation board',
                    subtitle:
                        'Leads by negotiation stage, scoped by the '
                        'server to your assignment.',
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text('All ($allTotal)'),
                          selected: _stage == null,
                          onSelected: (_) => _load(null),
                        ),
                        for (final entry in _stageCounts)
                          if (entry.stage != null)
                            ChoiceChip(
                              label: Text(
                                '${Fmt.humanize(entry.stage)} '
                                '(${entry.count})',
                              ),
                              selected: _stage == entry.stage,
                              onSelected: (_) => _load(entry.stage),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(),
                    SizedBox(height: 10),
                    Text('Loading board…'),
                  ],
                ),
              ),
            )
          else if (_error != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NoticeBanner(message: _error!.message, isError: true),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _load(_stage),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          else if (_items.isEmpty)
            const SliverToBoxAdapter(
              child: EmptyState(
                icon: Icons.handshake_outlined,
                title: 'No leads here',
                message:
                    'No leads are in this negotiation stage in '
                    'your scope yet.',
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: PageBody(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Showing ${_items.length} of $_total',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
              ),
            ),
            SliverList.builder(
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final entry = _items[index];
                return PageBody(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.handshake_outlined),
                        title: Text(entry.businessName),
                        subtitle: Text(
                          [
                            if (entry.category != null) entry.category!,
                            if (entry.city != null) entry.city!,
                            if (entry.nextAction != null)
                              'Next: ${entry.nextAction}',
                            if (entry.nextActionDueAt != null)
                              'Due ${Fmt.dateTime(entry.nextActionDueAt)}',
                            if (entry.stageChangedAt != null)
                              'Stage since '
                                  '${Fmt.dateTime(entry.stageChangedAt)}',
                            if (entry.doNotContact) 'Do not contact',
                          ].join(' · '),
                        ),
                        trailing: StatusChip(status: entry.stage),
                        onTap: canOpenLead && entry.leadId.isNotEmpty
                            ? () => context.push('/crm/leads/${entry.leadId}')
                            : null,
                      ),
                    ),
                  ),
                );
              },
            ),
            if (_items.length < _total)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: OutlinedButton.icon(
                      onPressed: _loadingMore ? null : _loadMore,
                      icon: const Icon(Icons.expand_more),
                      label: Text(
                        _loadingMore ? 'Loading…' : 'Load more leads',
                      ),
                    ),
                  ),
                ),
              ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}
