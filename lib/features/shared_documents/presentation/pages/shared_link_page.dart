// Open a private LeadTend link: an invoice or a business
// analysis report, without an account.
//
// Why: LeadTend emails these private links; until now they only
// worked on the website. Pasting the link (or its token) here
// opens the same document in the app — invoice totals, items and
// honest provider state, or the full analysis report with scores
// and sections.
//
// Depends on: SharedDocumentsRepository (GET
// /api/v1/public/invoices/{token} and
// /api/v1/public/analysis/{token}; public, rate-limited, no
// session, no permission key, no step-up — the 64-hex token is
// the credential). The pasted link/token lives in memory only:
// never persisted, cached or logged, and the field clears once a
// document opens. Unknown/revoked/expired links answer an
// indistinguishable refusal, shown verbatim.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents.dart';
import 'package:leadtend_app/features/shared_documents/presentation/widgets/checkout_providers_card.dart';
import 'package:material_ui/material_ui.dart';

enum _DocumentKind { invoice, analysis }

/// Extracts the credential from a pasted private link (or a bare
/// token) and detects which document it opens. Returns null when
/// nothing usable was pasted. Pure and testable; the token itself
/// is never stored anywhere by this helper.
({_DocumentKind kind, String token})? _parseSharedDocumentLink(
  String raw,
  _DocumentKind selected,
) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  for (final (marker, kind) in [
    ('/invoices/', _DocumentKind.invoice),
    ('/invoice/', _DocumentKind.invoice),
    ('/analysis/', _DocumentKind.analysis),
  ]) {
    final at = text.indexOf(marker);
    if (at >= 0) {
      final rest = text.substring(at + marker.length);
      final token = rest.split(RegExp(r'[/?#\s]')).first;
      if (token.isEmpty) return null;
      try {
        return (kind: kind, token: Uri.decodeComponent(token));
      } on ArgumentError {
        // Malformed percent escape in a pasted link: an invalid
        // paste the visitor can correct, never an uncaught throw.
        return null;
      }
    }
  }
  // A bare token (no slashes/spaces) uses the selected kind.
  if (text.contains(RegExp(r'[\s/]'))) return null;
  return (kind: selected, token: text);
}

class SharedLinkPage extends ConsumerStatefulWidget {
  const SharedLinkPage({super.key});

  @override
  ConsumerState<SharedLinkPage> createState() => _SharedLinkPageState();
}

class _SharedLinkPageState extends ConsumerState<SharedLinkPage> {
  final _linkController = TextEditingController();
  _DocumentKind _kind = _DocumentKind.invoice;
  bool _opening = false;
  String? _error;
  PublicInvoice? _invoice;
  PublicAnalysisReport? _report;

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_opening) return;
    final parsed = _parseSharedDocumentLink(_linkController.text, _kind);
    if (parsed == null) {
      setState(
        () => _error =
            'Paste the full private link from your email, or the '
            'token on its own.',
      );
      return;
    }
    setState(() {
      _opening = true;
      _error = null;
    });
    final repo = ref.read(sharedDocumentsRepositoryProvider);
    try {
      if (parsed.kind == _DocumentKind.invoice) {
        final result = await repo.publicInvoice(parsed.token);
        if (!mounted) return;
        final invoice = result.valueOrNull;
        if (invoice == null) {
          setState(() => _error = result.failureOrNull!.message);
          return;
        }
        _linkController.clear();
        setState(() {
          _invoice = invoice;
          _report = null;
        });
      } else {
        final result = await repo.publicAnalysis(parsed.token);
        if (!mounted) return;
        final report = result.valueOrNull;
        if (report == null) {
          setState(() => _error = result.failureOrNull!.message);
          return;
        }
        _linkController.clear();
        setState(() {
          _report = report;
          _invoice = null;
        });
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        const PageHeader(
          title: 'Open a shared link',
          subtitle: 'Invoice or analysis report — no account needed',
        ),
        PageBody(
          maxWidth: 760,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionCard(
                  icon: Icons.link_outlined,
                  title: 'Your private link',
                  subtitle:
                      'It is never stored in the app; the field '
                      'clears once the document opens.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<_DocumentKind>(
                        segments: const [
                          ButtonSegment(
                            value: _DocumentKind.invoice,
                            label: Text('Invoice'),
                            icon: Icon(Icons.receipt_long_outlined),
                          ),
                          ButtonSegment(
                            value: _DocumentKind.analysis,
                            label: Text('Analysis'),
                            icon: Icon(Icons.analytics_outlined),
                          ),
                        ],
                        selected: {_kind},
                        onSelectionChanged: (selection) =>
                            setState(() => _kind = selection.first),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        key: const Key('shared-link-field'),
                        controller: _linkController,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: const InputDecoration(
                          labelText: 'Private link or token',
                          hintText: 'Paste the link from your email',
                        ),
                        onSubmitted: (_) => _open(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          key: const Key('shared-link-error'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        key: const Key('shared-link-open-button'),
                        onPressed: _opening ? null : _open,
                        icon: _opening
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.lock_open_outlined),
                        label: Text(_opening ? 'Opening…' : 'Open document'),
                      ),
                    ],
                  ),
                ),
                if (_invoice != null) ...[
                  const SizedBox(height: 16),
                  _InvoiceView(invoice: _invoice!),
                ],
                if (_report != null) ...[
                  const SizedBox(height: 16),
                  _AnalysisView(report: _report!),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InvoiceView extends ConsumerWidget {
  const _InvoiceView({required this.invoice});

  final PublicInvoice invoice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final paylink = invoice.moonpayPaylinkUrl;
    return SectionCard(
      key: const Key('shared-invoice-view'),
      icon: Icons.receipt_long_outlined,
      title: invoice.number == null ? 'Invoice' : 'Invoice ${invoice.number}',
      subtitle: [
        if (invoice.customerCompany != null) invoice.customerCompany,
        if (invoice.customerName != null) invoice.customerName,
        Fmt.humanize(invoice.status),
      ].join(' · '),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in invoice.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.str('description') ?? 'Item',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    Fmt.moneyMinor(
                      ((item.decimal('quantity') ?? 1) *
                              (item.integer('unit_amount_minor') ?? 0))
                          .round(),
                      currency: invoice.currency,
                    ),
                  ),
                ],
              ),
            ),
          const Divider(),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                Fmt.moneyMinor(invoice.totalMinor, currency: invoice.currency),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (invoice.issueDate != null)
                'Issued ${Fmt.date(invoice.issueDate)}',
              if (invoice.dueDate != null) 'Due ${Fmt.date(invoice.dueDate)}',
              if (invoice.paidAt != null) 'Paid ${Fmt.date(invoice.paidAt)}',
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (invoice.notes != null) ...[
            const SizedBox(height: 8),
            Text(invoice.notes!, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: 16),
          if (invoice.isPaid)
            Text(
              'This invoice is paid. Thank you.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            )
          else if (!invoice.isPayable)
            Text(
              'This invoice is not payable online right now. '
              'LeadTend will confirm how to pay.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else ...[
            PaymentProviderRows(providers: invoice.providers),
            if (paylink != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('shared-invoice-moonpay-button'),
                onPressed: () async {
                  final opened = await ref.read(externalUrlLauncherProvider)(
                    Uri.parse(paylink),
                  );
                  if (!opened && context.mounted) {
                    showSnack(context, 'Could not open the payment page.');
                  }
                },
                icon: const Icon(Icons.open_in_new),
                label: const Text('Pay with MoonPay'),
              ),
            ] else
              Text(
                'No online payment button is available for this '
                'invoice in the app right now; the amount above is '
                'exact, and LeadTend will confirm how to pay.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _AnalysisView extends StatelessWidget {
  const _AnalysisView({required this.report});

  final PublicAnalysisReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          key: const Key('shared-analysis-view'),
          icon: Icons.analytics_outlined,
          title: report.businessName ?? 'Business analysis',
          subtitle: [
            if (report.category != null) report.category,
            if (report.place != null) report.place,
            if (report.rating != null)
              '${report.rating!.toStringAsFixed(1)} rating'
                  '${report.reviewCount == null ? '' : ' · ${report.reviewCount} reviews'}',
          ].join(' · '),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (report.scores.isEmpty)
                Text(
                  'No scores were published in this report.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (name, value) in report.scores)
                      Chip(
                        label: Text('${Fmt.humanize(name)} $value/100'),
                        avatar: const Icon(Icons.speed_outlined, size: 18),
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              Text(
                [
                  if (report.generatedAt != null)
                    'Generated ${Fmt.date(report.generatedAt)}',
                  if (report.expiresAt != null)
                    'Link expires ${Fmt.date(report.expiresAt)}',
                ].join(' · '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        for (final section in report.sections) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: section.title ?? 'Section',
            subtitle: section.eyebrow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (section.summary != null)
                  Text(section.summary!, style: theme.textTheme.bodyMedium),
                for (final bullet in section.bullets)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('•  '),
                        Expanded(child: Text(bullet)),
                      ],
                    ),
                  ),
                for (final metric in section.metrics)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Expanded(child: Text(metric.str('label') ?? 'Metric')),
                        Text(
                          metric['value']?.toString() ?? '—',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (report.services.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            icon: Icons.design_services_outlined,
            title: 'Recommended services',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final service in report.services)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.str('title') ?? 'Service',
                          style: theme.textTheme.titleSmall,
                        ),
                        if (service.str('tagline') != null)
                          Text(
                            service.str('tagline')!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
