import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/profile/domain/entities/webhooks.dart';
import 'package:leadtend_app/features/profile/presentation/controllers/profile_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Webhooks: workspace webhook endpoints, rendered only
/// with `developer.view` or `developer.manage` (the caller gates;
/// the list and delivery logs are fetched only with
/// `developer.view`, a manage-only session sees an honest notice
/// and can still create an endpoint). Create/edit/enable-disable/
/// delete/rotate/test/replay need `developer.manage` and a fresh
/// step-up server-side — a `step_up_required` answer prompts for
/// password/TOTP and retries once. A created or rotated signing
/// secret is shown exactly once (copy/share), then dropped: never
/// cached, logged or stored. Every state shown is the server's,
/// refreshed only after confirmation.
class WebhooksSection extends ConsumerStatefulWidget {
  const WebhooksSection({super.key, this.shareOverride});

  /// Test seam over the platform share sheet.
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  ConsumerState<WebhooksSection> createState() => _WebhooksSectionState();
}

class _WebhooksSectionState extends ConsumerState<WebhooksSection> {
  bool _busy = false;

  bool _needsStepUp(Result<Object?> result) =>
      result.failureOrNull?.code == 'step_up_required';

  /// Runs [action]; on `step_up_required`, prompts for proof and
  /// retries exactly once.
  Future<Result<T>> _withStepUp<T>(Future<Result<T>> Function() action) async {
    var result = await action();
    if (_needsStepUp(result) && mounted) {
      if (await _promptStepUp()) result = await action();
    }
    return result;
  }

  Future<bool> _promptStepUp() async {
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => const _StepUpDialog(),
    );
    if (proof == null || !mounted) return false;
    final result = await ref
        .read(profileRepositoryProvider)
        .stepUp(password: proof.password, code: proof.code);
    if (!mounted) return false;
    return result.fold((_) => true, (failure) {
      showSnack(context, failure.message);
      return false;
    });
  }

  Future<void> _showSecret(
    WebhookEndpointSecret created, {
    required bool rotated,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SecretDialog(
        created: created,
        rotated: rotated,
        shareOverride: widget.shareOverride,
      ),
    );
  }

  /// Shared mutation runner: busy state, step-up retry, honest
  /// failure snack (including the server's 503 when signing is
  /// not configured), list refresh only after confirmation.
  Future<T?> _mutate<T>(Future<Result<T>> Function() action) async {
    setState(() => _busy = true);
    final result = await _withStepUp(action);
    if (!mounted) return null;
    setState(() => _busy = false);
    final value = result.valueOrNull;
    if (value == null) {
      showSnack(context, result.failureOrNull!.message);
      return null;
    }
    ref.invalidate(webhookEndpointsProvider);
    return value;
  }

  Future<void> _create() async {
    final input = await showDialog<CreateWebhookInput>(
      context: context,
      builder: (_) => const _WebhookFormDialog(),
    );
    if (input == null || !mounted) return;
    final repo = ref.read(profileRepositoryProvider);
    final created = await _mutate(() => repo.createWebhookEndpoint(input));
    if (created == null || !mounted) return;
    await _showSecret(created, rotated: false);
  }

  Future<void> _edit(WebhookEndpoint endpoint) async {
    final input = await showDialog<CreateWebhookInput>(
      context: context,
      builder: (_) => _WebhookFormDialog(existing: endpoint),
    );
    if (input == null || !mounted) return;
    final repo = ref.read(profileRepositoryProvider);
    final updated = await _mutate(
      () => repo.updateWebhookEndpoint(
        endpoint.id,
        UpdateWebhookInput(
          name: input.name,
          url: input.url,
          eventTypes: input.eventTypes,
        ),
      ),
    );
    if (updated != null && mounted) showSnack(context, 'Webhook updated.');
  }

  Future<void> _setEnabled(WebhookEndpoint endpoint, bool enabled) async {
    final repo = ref.read(profileRepositoryProvider);
    final updated = await _mutate(
      () => repo.updateWebhookEndpoint(
        endpoint.id,
        UpdateWebhookInput(enabled: enabled),
      ),
    );
    if (updated != null && mounted) {
      showSnack(
        context,
        enabled
            ? 'Webhook enabled. Its failure counter was reset.'
            : 'Webhook disabled. No events will be delivered.',
      );
    }
  }

  Future<void> _delete(WebhookEndpoint endpoint) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete “${endpoint.name}”?',
      message:
          'The endpoint and its delivery history are permanently '
          'deleted. This cannot be undone.',
      confirmLabel: 'Delete webhook',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final repo = ref.read(profileRepositoryProvider);
    setState(() => _busy = true);
    final result = await _withStepUp(
      () => repo.deleteWebhookEndpoint(endpoint.id),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(context, 'Webhook deleted.');
      ref.invalidate(webhookEndpointsProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _rotate(WebhookEndpoint endpoint) async {
    final graceHours = await showDialog<int>(
      context: context,
      builder: (_) => _RotateWebhookDialog(endpointName: endpoint.name),
    );
    if (graceHours == null || !mounted) return;
    final repo = ref.read(profileRepositoryProvider);
    final rotated = await _mutate(
      () => repo.rotateWebhookSecret(endpoint.id, graceHours),
    );
    if (rotated == null || !mounted) return;
    await _showSecret(rotated, rotated: true);
  }

  Future<void> _test(WebhookEndpoint endpoint) async {
    final repo = ref.read(profileRepositoryProvider);
    final queued = await _mutate(() => repo.testWebhookEndpoint(endpoint.id));
    if (queued != null && mounted) {
      showSnack(context, 'Test event queued for delivery.');
      // An expanded delivery panel must show the queued test
      // delivery without being closed and reopened (Codex P2).
      ref.invalidate(webhookDeliveriesProvider);
    }
  }

  Future<void> _replay(
    WebhookEndpoint endpoint,
    WebhookDelivery delivery,
  ) async {
    final repo = ref.read(profileRepositoryProvider);
    final queued = await _mutate(
      () => repo.replayWebhookDelivery(endpoint.id, delivery.id),
    );
    if (queued != null && mounted) {
      showSnack(context, 'Delivery queued for replay.');
      ref.invalidate(webhookDeliveriesProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canView = capabilities.has(Perm.developerView);
    final canManage = capabilities.has(Perm.developerManage);
    return SectionCard(
      title: 'Webhooks',
      icon: Icons.webhook_outlined,
      subtitle: 'Signed event deliveries to your own systems',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canManage) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const Key('webhook-create-button'),
                onPressed: _busy ? null : _create,
                icon: const Icon(Icons.add),
                label: const Text('Create webhook'),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (!canView)
            const Text(
              'You can create webhooks, but viewing existing '
              'endpoints and deliveries needs the developer view '
              'permission.',
            )
          else
            _WebhookList(
              canManage: canManage,
              busy: _busy,
              onCreate: _create,
              onEdit: _edit,
              onSetEnabled: _setEnabled,
              onDelete: _delete,
              onRotate: _rotate,
              onTest: _test,
              onReplay: _replay,
            ),
        ],
      ),
    );
  }
}

class _WebhookList extends ConsumerStatefulWidget {
  const _WebhookList({
    required this.canManage,
    required this.busy,
    required this.onCreate,
    required this.onEdit,
    required this.onSetEnabled,
    required this.onDelete,
    required this.onRotate,
    required this.onTest,
    required this.onReplay,
  });

  final bool canManage;
  final bool busy;
  final Future<void> Function() onCreate;
  final Future<void> Function(WebhookEndpoint endpoint) onEdit;
  final Future<void> Function(WebhookEndpoint endpoint, bool enabled)
  onSetEnabled;
  final Future<void> Function(WebhookEndpoint endpoint) onDelete;
  final Future<void> Function(WebhookEndpoint endpoint) onRotate;
  final Future<void> Function(WebhookEndpoint endpoint) onTest;
  final Future<void> Function(WebhookEndpoint, WebhookDelivery) onReplay;

  @override
  ConsumerState<_WebhookList> createState() => _WebhookListState();
}

class _WebhookListState extends ConsumerState<_WebhookList> {
  final _expanded = <String>{};

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(webhookEndpointsProvider)
        .when(
          data: (list) => _body(context, list),
          loading: () => const LoadingState(label: 'Loading webhooks…'),
          error: (error, _) => ErrorState(
            failure: error is Failure
                ? error
                : UnknownFailure(error.toString()),
            onRetry: () => ref.invalidate(webhookEndpointsProvider),
          ),
        );
  }

  Widget _body(BuildContext context, WebhookEndpointList list) {
    if (list.items.isEmpty) {
      return EmptyState(
        icon: Icons.webhook_outlined,
        title: 'No webhooks yet',
        message: widget.canManage
            ? 'Create an endpoint to receive signed lead and API-key '
                  'events at your own HTTPS URL.'
            : 'No endpoints exist in this workspace. Creating one '
                  'needs the developer manage permission.',
        action: widget.canManage
            ? FilledButton.icon(
                onPressed: widget.busy ? null : widget.onCreate,
                icon: const Icon(Icons.add),
                label: const Text('Create webhook'),
              )
            : null,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.canManage) ...[
          const NoticeBanner(
            message:
                'You can view webhooks and deliveries but not '
                'change them. Creating, editing, rotating, testing '
                'or replaying needs the developer manage permission.',
          ),
          const SizedBox(height: 12),
        ],
        if (list.total > list.items.length) ...[
          Text(
            'Showing ${list.items.length} of ${list.total} endpoints.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
        ],
        for (final (index, endpoint) in list.items.indexed) ...[
          if (index > 0) const Divider(height: 24),
          _row(context, endpoint),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, WebhookEndpoint endpoint) {
    final theme = Theme.of(context);
    final expanded = _expanded.contains(endpoint.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(endpoint.name, style: theme.textTheme.titleSmall),
            ),
            StatusChip(status: endpoint.enabled ? 'Enabled' : 'Disabled'),
          ],
        ),
        const SizedBox(height: 4),
        Text(endpoint.url, style: theme.textTheme.bodySmall),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final eventType in endpoint.eventTypes)
              LtTag(label: eventType),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          [
            'Secret v${endpoint.secretVersion}',
            endpoint.consecutiveFailures == 0
                ? 'No consecutive failures'
                : '${endpoint.consecutiveFailures} consecutive failures',
            'Created ${Fmt.date(endpoint.createdAt)}',
          ].join(' · '),
          style: theme.textTheme.bodySmall,
        ),
        if (endpoint.disabledReason != null) ...[
          const SizedBox(height: 6),
          NoticeBanner(
            message: 'Disabled by the server: ${endpoint.disabledReason}',
            isError: true,
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: Key('webhook-deliveries-${endpoint.id}'),
              onPressed: () => setState(() {
                if (expanded) {
                  _expanded.remove(endpoint.id);
                } else {
                  _expanded.add(endpoint.id);
                }
              }),
              icon: Icon(
                expanded ? Icons.expand_less : Icons.receipt_long_outlined,
              ),
              label: const Text('Deliveries'),
            ),
            if (widget.canManage) ...[
              if (endpoint.enabled)
                OutlinedButton.icon(
                  key: Key('webhook-test-${endpoint.id}'),
                  onPressed: widget.busy ? null : () => widget.onTest(endpoint),
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Send test'),
                ),
              OutlinedButton.icon(
                key: Key('webhook-edit-${endpoint.id}'),
                onPressed: widget.busy ? null : () => widget.onEdit(endpoint),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
              ),
              OutlinedButton.icon(
                key: Key('webhook-toggle-${endpoint.id}'),
                onPressed: widget.busy
                    ? null
                    : () => widget.onSetEnabled(endpoint, !endpoint.enabled),
                icon: Icon(
                  endpoint.enabled
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                ),
                label: Text(endpoint.enabled ? 'Disable' : 'Enable'),
              ),
              OutlinedButton.icon(
                key: Key('webhook-rotate-${endpoint.id}'),
                onPressed: widget.busy ? null : () => widget.onRotate(endpoint),
                icon: const Icon(Icons.autorenew_outlined),
                label: const Text('Rotate secret'),
              ),
              TextButton.icon(
                key: Key('webhook-delete-${endpoint.id}'),
                onPressed: widget.busy ? null : () => widget.onDelete(endpoint),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
              ),
            ],
          ],
        ),
        if (expanded) ...[
          const SizedBox(height: 12),
          _DeliveriesPanel(
            endpoint: endpoint,
            canManage: widget.canManage,
            busy: widget.busy,
            onReplay: widget.onReplay,
          ),
        ],
      ],
    );
  }
}

/// Delivery log for one endpoint with status filter chips. Replay
/// is offered only on dead deliveries and only with manage.
class _DeliveriesPanel extends ConsumerStatefulWidget {
  const _DeliveriesPanel({
    required this.endpoint,
    required this.canManage,
    required this.busy,
    required this.onReplay,
  });

  final WebhookEndpoint endpoint;
  final bool canManage;
  final bool busy;
  final Future<void> Function(WebhookEndpoint, WebhookDelivery) onReplay;

  @override
  ConsumerState<_DeliveriesPanel> createState() => _DeliveriesPanelState();
}

class _DeliveriesPanelState extends ConsumerState<_DeliveriesPanel> {
  String? _status;

  /// Pages beyond the first, appended via "Load more" (the
  /// server pages with limit/offset; older dead deliveries must
  /// stay reachable for replay — Codex P2).
  final _extra = <WebhookDelivery>[];
  bool _loadingMore = false;

  Future<void> _loadMore(int shown) async {
    setState(() => _loadingMore = true);
    final result = await ref
        .read(profileRepositoryProvider)
        .webhookDeliveries(widget.endpoint.id, status: _status, offset: shown);
    if (!mounted) return;
    setState(() => _loadingMore = false);
    result.fold(
      (page) => setState(() => _extra.addAll(page.items)),
      (failure) => showSnack(context, failure.message),
    );
  }

  @override
  Widget build(BuildContext context) {
    final key = (widget.endpoint.id, _status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: Key('webhook-delivery-filter-all-${widget.endpoint.id}'),
              label: const Text('All'),
              selected: _status == null,
              onSelected: (_) => setState(() {
                _status = null;
                _extra.clear();
              }),
            ),
            for (final status in webhookDeliveryStatuses)
              ChoiceChip(
                key: Key(
                  'webhook-delivery-filter-$status-${widget.endpoint.id}',
                ),
                label: Text(Fmt.humanize(status)),
                selected: _status == status,
                onSelected: (_) => setState(() {
                  _status = status;
                  _extra.clear();
                }),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ref
            .watch(webhookDeliveriesProvider(key))
            .when(
              data: (list) => _body(context, list),
              loading: () => const LoadingState(label: 'Loading deliveries…'),
              error: (error, _) => ErrorState(
                failure: error is Failure
                    ? error
                    : UnknownFailure(error.toString()),
                onRetry: () => ref.invalidate(webhookDeliveriesProvider(key)),
              ),
            ),
      ],
    );
  }

  Widget _body(BuildContext context, WebhookDeliveryList list) {
    final items = [...list.items, ..._extra];
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No deliveries',
        message: _status == null
            ? 'Nothing has been delivered to this endpoint yet.'
            : 'No ${_status!} deliveries for this endpoint.',
      );
    }
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (list.total > items.length) ...[
          Text(
            'Showing ${items.length} of ${list.total} deliveries.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
        ],
        for (final (index, delivery) in items.indexed) ...[
          if (index > 0) const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  delivery.eventType,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              StatusChip(status: Fmt.humanize(delivery.status)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              '${delivery.attempts} attempts',
              if (delivery.lastStatusCode != null)
                'HTTP ${delivery.lastStatusCode}',
              if (delivery.deliveredAt != null)
                'Delivered ${Fmt.dateTime(delivery.deliveredAt)}',
              if (delivery.nextAttemptAt != null && !delivery.isDead)
                'Next attempt ${Fmt.dateTime(delivery.nextAttemptAt)}',
              'Created ${Fmt.dateTime(delivery.createdAt)}',
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
          if (delivery.lastError != null) ...[
            const SizedBox(height: 4),
            Text(
              delivery.lastError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          if (delivery.isDead && widget.canManage) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: Key('webhook-replay-${delivery.id}'),
                onPressed: widget.busy
                    ? null
                    : () => widget.onReplay(widget.endpoint, delivery),
                icon: const Icon(Icons.replay_outlined),
                label: const Text('Replay delivery'),
              ),
            ),
          ],
        ],
        if (list.total > items.length) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: Key('webhook-deliveries-more-${widget.endpoint.id}'),
              onPressed: _loadingMore ? null : () => _loadMore(items.length),
              icon: const Icon(Icons.expand_more),
              label: Text(_loadingMore ? 'Loading…' : 'Load more deliveries'),
            ),
          ),
        ],
      ],
    );
  }
}

/// Create/edit form mirroring the server bounds: name 1–120, an
/// HTTPS URL on the default port, at least one event type from
/// the closed catalog (sent in catalog order).
class _WebhookFormDialog extends StatefulWidget {
  const _WebhookFormDialog({this.existing});

  final WebhookEndpoint? existing;

  @override
  State<_WebhookFormDialog> createState() => _WebhookFormDialogState();
}

class _WebhookFormDialogState extends State<_WebhookFormDialog> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _url = TextEditingController(text: widget.existing?.url ?? '');
  late final _events = <String>{...?widget.existing?.eventTypes};

  bool get _editing => widget.existing != null;

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    super.dispose();
  }

  String? get _error {
    final name = _name.text.trim();
    if (name.isEmpty) return 'Give the webhook a name.';
    if (name.length > WebhookRules.maxNameLength) {
      return 'Name must be at most ${WebhookRules.maxNameLength} characters.';
    }
    final urlError = WebhookRules.urlError(_url.text);
    if (urlError != null) return urlError;
    if (_events.isEmpty) return 'Select at least one event type.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return AlertDialog(
      title: Text(_editing ? 'Edit webhook' : 'Create webhook'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('webhook-name'),
              controller: _name,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. CRM sync',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('webhook-url'),
              controller: _url,
              autocorrect: false,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Endpoint URL (HTTPS)',
                hintText: 'https://example.com/hooks/leadtend',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            Text('Events', style: Theme.of(context).textTheme.titleSmall),
            const Text('Signed deliveries are sent for these events.'),
            for (final event in webhookEventCatalog)
              CheckboxListTile(
                key: Key('webhook-event-${event.key}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(event.key),
                subtitle: Text(event.description),
                value: _events.contains(event.key),
                onChanged: (checked) => setState(() {
                  if (checked ?? false) {
                    _events.add(event.key);
                  } else {
                    _events.remove(event.key);
                  }
                }),
              ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('webhook-form-submit'),
          onPressed: error == null
              ? () => Navigator.pop(
                  context,
                  CreateWebhookInput(
                    name: _name.text.trim(),
                    url: _url.text.trim(),
                    // Catalog order, matching the server's canonical
                    // stored form.
                    eventTypes: [
                      for (final event in webhookEventCatalog)
                        if (_events.contains(event.key)) event.key,
                    ],
                  ),
                )
              : null,
          child: Text(_editing ? 'Save changes' : 'Create webhook'),
        ),
      ],
    );
  }
}

class _RotateWebhookDialog extends StatefulWidget {
  const _RotateWebhookDialog({required this.endpointName});
  final String endpointName;

  @override
  State<_RotateWebhookDialog> createState() => _RotateWebhookDialogState();
}

class _RotateWebhookDialogState extends State<_RotateWebhookDialog> {
  final _grace = TextEditingController(
    text: '${WebhookRules.defaultGraceHours}',
  );

  @override
  void dispose() {
    _grace.dispose();
    super.dispose();
  }

  int? get _graceHours {
    final value = int.tryParse(_grace.text.trim());
    if (value == null || value < 0 || value > WebhookRules.maxGraceHours) {
      return null;
    }
    return value;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      // Phone height at large text: title + content
      // scroll instead of overflowing the dialog.
      scrollable: true,
      title: Text('Rotate secret for “${widget.endpointName}”?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'A new signing secret is issued and shown once. The '
            'previous secret keeps verifying deliveries during the '
            'grace period.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('webhook-grace-hours'),
            controller: _grace,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Grace period (hours, 0–72)',
              helperText: '0 stops the previous secret immediately.',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_graceHours == null) ...[
            const SizedBox(height: 10),
            Text(
              'Grace must be 0–${WebhookRules.maxGraceHours} hours.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('webhook-rotate-submit'),
          onPressed: _graceHours == null
              ? null
              : () => Navigator.pop(context, _graceHours),
          child: const Text('Rotate secret'),
        ),
      ],
    );
  }
}

/// The one and only place the raw signing secret appears. Closing
/// the dialog drops it; nothing persists it.
class _SecretDialog extends StatelessWidget {
  const _SecretDialog({
    required this.created,
    required this.rotated,
    this.shareOverride,
  });

  final WebhookEndpointSecret created;
  final bool rotated;
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  Widget build(BuildContext context) {
    // Non-poppable: system Back must not discard the only copy
    // of the secret before explicit dismissal.
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(
          rotated ? 'New signing secret' : 'Copy your signing secret now',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NoticeBanner(
                message:
                    'This signing secret for “${created.endpoint.name}” '
                    'is shown only once. Store it somewhere safe — it '
                    'cannot be shown again. Use it to verify the '
                    'signature on every delivery.',
                isError: true,
              ),
              const SizedBox(height: 12),
              SelectableText(
                created.signingSecret,
                key: const Key('webhook-secret'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            key: const Key('webhook-secret-copy'),
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: created.signingSecret),
              );
              if (context.mounted) showSnack(context, 'Signing secret copied.');
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copy'),
          ),
          TextButton.icon(
            key: const Key('webhook-secret-share'),
            onPressed: () async {
              final share = shareOverride ?? SharePlus.instance.share;
              try {
                await share(
                  ShareParams(
                    text: created.signingSecret,
                    subject:
                        'LeadTend webhook signing secret: '
                        '${created.endpoint.name}',
                  ),
                );
              } on Object {
                if (context.mounted) {
                  showSnack(
                    context,
                    'Sharing is not available on this device. '
                    'Copy the secret instead.',
                  );
                }
              }
            },
            icon: const Icon(Icons.share_outlined),
            label: const Text('Share'),
          ),
          FilledButton(
            key: const Key('webhook-secret-done'),
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

/// Password-or-TOTP prompt (same pattern as API keys); the proof
/// is sent once and never stored.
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
      // Phone height at large text: title + content
      // scroll instead of overflowing the dialog.
      scrollable: true,
      title: const Text('Confirm it is you'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'This action needs a fresh confirmation. Enter your '
            'password or your authenticator code.',
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('stepup-password'),
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('stepup-code'),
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
          key: const Key('stepup-confirm'),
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
