import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/domain/usecases/services_usecases.dart';
import 'package:leadtend_app/features/services/presentation/controllers/services_controller.dart';

class ServicesPage extends ConsumerStatefulWidget {
  const ServicesPage({super.key});

  @override
  ConsumerState<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends ConsumerState<ServicesPage> {
  String _query = '';
  String? _group;

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    return Column(
      children: [
        const PageHeader(
          title: 'Services',
          subtitle: 'Published LeadTend services and starting prices',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: PageBody(
            child: SearchField(
              hint: 'Search services…',
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
        ),
        Expanded(
          child: catalog.when(
            data: (page) {
              final groups = serviceGroups(page.items);
              final filtered = filterServices(
                page.items,
                query: _query,
                group: _group,
              );
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(catalogProvider),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  children: [
                    PageBody(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  label: Text('All (${page.total})'),
                                  selected: _group == null,
                                  onSelected: (_) =>
                                      setState(() => _group = null),
                                ),
                                for (final group in groups) ...[
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    label: Text(Fmt.humanize(group)),
                                    selected: _group == group,
                                    onSelected: (_) =>
                                        setState(() => _group = group),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (filtered.isEmpty)
                            const EmptyState(
                              icon: Icons.search_off_outlined,
                              title: 'No matching services',
                              message: 'Try a different search or group.',
                            )
                          else
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final columns = constraints.maxWidth >= 1000
                                    ? 3
                                    : constraints.maxWidth >= 640
                                        ? 2
                                        : 1;
                                return GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisSpacing: 14,
                                    crossAxisSpacing: 14,
                                    mainAxisExtent: 196,
                                  ),
                                  itemCount: filtered.length,
                                  itemBuilder: (context, index) =>
                                      ServiceCard(service: filtered[index]),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
            loading: () => const SkeletonList(),
            error: (error, _) => ErrorState(
              failure:
                  error is Failure ? error : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(catalogProvider),
            ),
          ),
        ),
      ],
    );
  }
}

class ServiceCard extends StatelessWidget {
  const ServiceCard({super.key, required this.service});
  final ServiceOffering service;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/services/${service.code}'),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.design_services_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      Fmt.humanize(service.group),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if ((service.discountPercent ?? 0) > 0)
                    StatusChip(status: '-${service.discountPercent}%'),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                service.name,
                style: theme.textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Text(
                  service.tagline ?? '',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      service.priceLabel ??
                          Fmt.moneyUsd(service.effectivePriceUsd),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  Text(
                    Fmt.humanize(service.billingPeriod),
                    style: theme.textTheme.bodySmall,
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
