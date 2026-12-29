import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Mail delivery ledger (wave 55). Rendered only with
/// `mail.view` (the tab itself is gated in OperationsPage, so a
/// session without the key fetches nothing); dispatch/retry
/// additionally need `mail.manage`. The backend also requires
/// the platform workspace and a fresh step-up for mutations —
/// a `step_up_required` answer prompts for password/TOTP and
/// retries exactly once. Recipient addresses are PII: live-only,
/// never cached.
class MailAdminTab extends ConsumerStatefulWidget {
  const MailAdminTab({super.key});

  @override
  ConsumerState<MailAdminTab> createState() => _MailAdminTabState();
}

class _MailAdminTabState extends ConsumerState<MailAdminTab> {
  String _status = '';
  bool _busy = false;

  /// Pages beyond the first, appended by Load more (offset
  /// pagination against the server total). Reset on filter
  /// change and pull-to-refresh.
  List<MailOutboxItem> _extraItems = const [];
  bool _loadingMore = false;

  static const _filters = <(String, String)>[
    ('', 'All'),
    ('queued', 'Queued'),
    ('sending', 'Sending'),
    ('sent', 'Sent'),
    ('failed', 'Failed'),
    ('not_configured', 'Not configured'),
    ('dead', 'Dead'),
  ];

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canManage = capabilities.has(Perm.mailManage);
    if (!capabilities.has(Perm.mailView)) {
      // mail.manage without mail.view: dispatch only. The ledger
      // (recipient PII) is never fetched without mail.view.
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: PageBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const NoticeBanner(
                message:
                    'Your role can dispatch due mail but cannot view '
                    'the delivery ledger (mail.view). No recipient '
                    'data is loaded.',
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _dispatch,
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Dispatch now'),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final page = ref.watch(mailOutboxProvider(_status));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in _filters)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(filter.$2),
                            selected: _status == filter.$1,
                            onSelected: (_) =>
                                setState(() => _status = filter.$1),
                          ),
                        ),
                    ],
                  ),
                ),
                if (canManage) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _dispatch,
                      icon: const Icon(Icons.send_outlined),
                      label: const Text('Dispatch now'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: page.when(
            loading: () => const LoadingState(label: 'Loading mail ledger…'),
            error: (error, _) => ErrorState(
              failure: error is Failure
                  ? error
                  : const UnknownFailure('Could not load the mail ledger.'),
              onRetry: () => ref.invalidate(mailOutboxProvider(_status)),
            ),
            data: (data) => RefreshIndicator(
              onRefresh: () async {
                setState(() => _extraItems = const []);
                ref.invalidate(mailOutboxProvider(_status));
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                children: [
                  PageBody(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SummaryCard(summary: data.summary),
                        const SizedBox(height: 14),
                        if (data.items.isEmpty)
                          const EmptyState(
                            icon: Icons.mark_email_read_outlined,
                            title: 'No mail here',
                            message:
                                'Transactional mail matching this filter '
                                'will appear here.',
                          )
                        else
                          for (final item in [...data.items, ..._extraItems])
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _MailTile(
                                item: item,
                                canRetry: canManage && item.canRetry,
                                busy: _busy,
                                onRetry: () => _retry(item),
                              ),
                            ),
                        if (data.items.length + _extraItems.length < data.total)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Column(
                              children: [
                                Text(
                                  'Showing '
                                  '${data.items.length + _extraItems.length} '
                                  'of ${data.total}',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                OutlinedButton.icon(
                                  onPressed: _loadingMore
                                      ? null
                                      : () => _loadMore(data),
                                  icon: const Icon(Icons.expand_more_outlined),
                                  label: const Text('Load more'),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _loadMore(MailOutboxPage first) async {
    setState(() => _loadingMore = true);
    final offset = first.items.length + _extraItems.length;
    final result = await ref
        .read(operationsRepositoryProvider)
        .mailOutbox(status: _status.isEmpty ? null : _status, offset: offset);
    if (!mounted) return;
    setState(() => _loadingMore = false);
    result.fold(
      (page) => setState(() {
        final seen = {
          for (final item in [...first.items, ..._extraItems]) item.id,
        };
        _extraItems = [
          ..._extraItems,
          ...page.items.where((item) => !seen.contains(item.id)),
        ];
      }),
      (failure) => _snack(failure.message),
    );
  }

  Future<void> _dispatch() async {
    setState(() => _busy = true);
    final repo = ref.read(operationsRepositoryProvider);
    var result = await repo.dispatchMail();
    if (_needsStepUp(result) && mounted) {
      if (await _promptStepUp()) result = await repo.dispatchMail();
    }
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((outcome) {
      ref.invalidate(mailOutboxProvider(_status));
      _snack(
        'Dispatch pass: ${outcome.claimed} claimed, ${outcome.sent} sent, '
        '${outcome.failed} failed, ${outcome.notConfigured} not '
        'configured, ${outcome.dead} dead.',
      );
    }, (failure) => _snack(failure.message));
  }

  Future<void> _retry(MailOutboxItem item) async {
    setState(() => _busy = true);
    final repo = ref.read(operationsRepositoryProvider);
    var result = await repo.retryMail(item.id);
    if (_needsStepUp(result) && mounted) {
      if (await _promptStepUp()) result = await repo.retryMail(item.id);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((updated) {
      ref.invalidate(mailOutboxProvider(_status));
      _snack('Requeued: ${updated.subject} is ${updated.status}.');
    }, (failure) => _snack(failure.message));
  }

  bool _needsStepUp(Result<Object?> result) =>
      result.failureOrNull?.code == 'step_up_required';

  /// Password-or-TOTP prompt; true only when the server accepted
  /// the proof. The proof is sent once and never stored.
  Future<bool> _promptStepUp() async {
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => const _StepUpDialog(),
    );
    if (proof == null || !mounted) return false;
    final result = await ref
        .read(operationsRepositoryProvider)
        .stepUp(password: proof.password, code: proof.code);
    if (!mounted) return false;
    return result.fold((_) => true, (failure) {
      _snack(failure.message);
      return false;
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});
  final MailOutboxSummary summary;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Delivery summary',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              Text('Queued ${summary.queued}'),
              Text('Sending ${summary.sending}'),
              Text('Sent ${summary.sent}'),
              Text('Failed ${summary.failed}'),
              Text('Not configured ${summary.notConfigured}'),
              Text('Dead ${summary.dead}'),
            ],
          ),
          const SizedBox(height: 10),
          if (!summary.smtpConfigured)
            const NoticeBanner(
              message:
                  'SMTP is not configured on the server, so mail cannot '
                  'be delivered until it is.',
              isError: true,
            )
          else if (!summary.encryptionConfigured)
            const NoticeBanner(
              message:
                  'Mail queue encryption is not configured: mail is '
                  'attempted once inline and cannot be retried.',
            )
          else
            const NoticeBanner(
              message: 'SMTP and queue encryption are configured.',
              isSuccess: true,
            ),
        ],
      ),
    );
  }
}

class _MailTile extends StatelessWidget {
  const _MailTile({
    required this.item,
    required this.canRetry,
    required this.busy,
    required this.onRetry,
  });
  final MailOutboxItem item;
  final bool canRetry;
  final bool busy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detail = [
      Fmt.humanize(item.kind),
      if (item.recipientEmail != null) item.recipientEmail!,
      'attempts ${item.attempts}/${item.maxAttempts}',
      if (item.lastError != null) item.lastError!,
      if (item.sentAt != null)
        'sent ${Fmt.dateTime(item.sentAt)}'
      else if (item.createdAt != null)
        Fmt.dateTime(item.createdAt),
    ].join(' · ');
    return PremiumCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.subject.isEmpty ? '(no subject)' : item.subject,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(detail, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusChip(status: item.status),
              if (canRetry)
                TextButton.icon(
                  onPressed: busy ? null : onRetry,
                  icon: const Icon(Icons.replay_outlined, size: 18),
                  label: const Text('Retry'),
                ),
            ],
          ),
        ],
      ),
    );
  }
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
            'This action needs a fresh confirmation. Enter your '
            'password or your authenticator code.',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 10),
          TextField(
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
          onPressed: () => Navigator.pop(context, (
            password: _password.text.trim().isEmpty ? null : _password.text,
            code: _code.text.trim().isEmpty ? null : _code.text.trim(),
          )),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}
