// Developer documentation + API-key usage section for the
// profile page, beside the API keys and webhooks it describes.
//
// Reason: the server generates the docs from the enforced scope /
// event / policy catalogs, so rendering them verbatim keeps the
// app honest about the public API contract; usage metering shows
// what each key actually did. Dependencies: profile controller
// providers (developerDocsProvider / developerUsageProvider),
// capabilities gate, design-system SectionCard/EmptyState/
// ErrorState. Fetches only with `developer.view`; a manage-only
// session sees an honest notice and zero requests are made.
// Live-only, never cached; no secret ever appears here (usage
// carries key prefixes only).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/presentation/controllers/profile_controller.dart';
import 'package:material_ui/material_ui.dart';

class DeveloperInsightsSection extends ConsumerStatefulWidget {
  const DeveloperInsightsSection({super.key});

  @override
  ConsumerState<DeveloperInsightsSection> createState() =>
      _DeveloperInsightsSectionState();
}

class _DeveloperInsightsSectionState
    extends ConsumerState<DeveloperInsightsSection> {
  int _usageDays = 30;

  @override
  Widget build(BuildContext context) {
    final canView = ref.watch(capabilitiesProvider).has(Perm.developerView);
    return SectionCard(
      title: 'Developer docs & usage',
      icon: Icons.menu_book_outlined,
      subtitle: 'Public API documentation and per-key usage metering',
      child: !canView
          ? const Text(
              'Viewing developer documentation and usage needs the '
              'developer view permission.',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_docsBody(), const SizedBox(height: 20), _usageBody()],
            ),
    );
  }

  Widget _docsBody() {
    return ref
        .watch(developerDocsProvider)
        .when(
          data: (docs) => _DeveloperDocsView(docs: docs),
          loading: () => const LoadingState(label: 'Loading developer docs…'),
          error: (error, _) => ErrorState(
            failure: error is Failure
                ? error
                : UnknownFailure(error.toString()),
            onRetry: () => ref.invalidate(developerDocsProvider),
          ),
        );
  }

  Widget _usageBody() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('API-key usage', style: theme.textTheme.titleSmall),
            ),
            SegmentedButton<int>(
              key: const Key('developer-usage-window'),
              segments: const [
                ButtonSegment(value: 7, label: Text('7d')),
                ButtonSegment(value: 30, label: Text('30d')),
                ButtonSegment(value: 90, label: Text('90d')),
              ],
              selected: {_usageDays},
              onSelectionChanged: (selection) =>
                  setState(() => _usageDays = selection.first),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ref
            .watch(developerUsageProvider(_usageDays))
            .when(
              data: (usage) => _DeveloperUsageView(usage: usage),
              loading: () => const LoadingState(label: 'Loading usage…'),
              error: (error, _) => ErrorState(
                failure: error is Failure
                    ? error
                    : UnknownFailure(error.toString()),
                onRetry: () =>
                    ref.invalidate(developerUsageProvider(_usageDays)),
              ),
            ),
      ],
    );
  }
}

class _DeveloperDocsView extends StatelessWidget {
  const _DeveloperDocsView({required this.docs});
  final DeveloperDocs docs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailRows(
          rows: [
            ('API version', docs.apiVersion),
            ('Version date', docs.versionDate),
            ('Base path', docs.basePath),
            ('Public API', docs.publicApiEnabled ? 'Enabled' : 'Not enabled'),
            (
              'Webhook signing',
              docs.webhooksConfigured ? 'Configured' : 'Not configured',
            ),
          ],
        ),
        if (!docs.publicApiEnabled) ...[
          const SizedBox(height: 8),
          const Text(
            'The public API is not enabled on this server yet; keys '
            'cannot authenticate until it is.',
          ),
        ],
        _PolicyText(title: 'Authentication', body: docs.authentication),
        _PolicyText(title: 'Versioning', body: docs.versioningPolicy),
        _PolicyText(title: 'Deprecation', body: docs.deprecationPolicy),
        _PolicyText(title: 'Rate limits', body: docs.rateLimitPolicy),
        _PolicyText(title: 'Webhook signing', body: docs.webhookSigning),
        _PolicyText(title: 'Webhook retries', body: docs.webhookRetryPolicy),
        const SizedBox(height: 16),
        Text('Scopes', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        if (docs.scopes.isEmpty)
          const Text('The server documents no scopes.')
        else
          for (final scope in docs.scopes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(scope.key),
              subtitle: Text(scope.description),
            ),
        const SizedBox(height: 12),
        Text('Webhook event types', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        if (docs.eventTypes.isEmpty)
          const Text('The server documents no event types.')
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final event in docs.eventTypes) Chip(label: Text(event)),
            ],
          ),
        const SizedBox(height: 16),
        Text('Endpoints', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        if (docs.endpoints.isEmpty)
          const Text('The server documents no endpoints.')
        else
          for (final endpoint in docs.endpoints)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text('${endpoint.method} ${endpoint.path}'),
              subtitle: Text(
                endpoint.scope == null
                    ? endpoint.description
                    : '${endpoint.description} · scope ${endpoint.scope}',
              ),
            ),
      ],
    );
  }
}

class _PolicyText extends StatelessWidget {
  const _PolicyText({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    if (body.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          SelectableText(body),
        ],
      ),
    );
  }
}

class _DeveloperUsageView extends StatelessWidget {
  const _DeveloperUsageView({required this.usage});
  final DeveloperUsage usage;

  @override
  Widget build(BuildContext context) {
    if (usage.items.isEmpty) {
      return EmptyState(
        compact: true,
        icon: Icons.bar_chart_outlined,
        title: 'No API keys yet',
        message:
            'Usage metering appears here once this workspace has '
            'API keys. Window: last ${usage.windowDays} days.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Last ${usage.windowDays} days · ${usage.totalRequests} '
          'requests · ${usage.totalErrors} errors across '
          '${usage.items.length} key${usage.items.length == 1 ? '' : 's'}',
        ),
        const SizedBox(height: 8),
        for (final item in usage.items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.key_outlined),
            title: Text(item.name.isEmpty ? item.keyPrefix : item.name),
            subtitle: Text(
              '${item.keyPrefix} · ${item.totalRequests} requests · '
              '${item.totalErrors} errors'
              '${item.days.isEmpty ? ' · no traffic in window' : ''}',
            ),
            trailing: item.days.isEmpty
                ? null
                : Text('${item.days.length}d active'),
          ),
      ],
    );
  }
}
