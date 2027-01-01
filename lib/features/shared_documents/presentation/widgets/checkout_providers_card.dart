// Published checkout provider availability card.
//
// Why: the Pricing page lists starting prices, but a visitor also
// needs the honest answer to "how can I pay?" — which providers
// are actually live right now. This card reads that state from
// the server instead of hardcoding it, so a disabled provider is
// shown disabled and an enabled one (CoinRemitter Bitcoin) is
// shown available, exactly as the backend reports.
//
// Depends on: SharedDocumentsRepository.checkoutConfig
// (GET /api/v1/public/checkout/config, public, no permission
// key). Publishable provider keys in the payload are never read
// or displayed. A failed read renders an honest inline error
// with retry; it never blocks the pricing catalog.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents.dart';
import 'package:material_ui/material_ui.dart';

/// Provider rows shared by the checkout card and the invoice view.
class PaymentProviderRows extends StatelessWidget {
  const PaymentProviderRows({super.key, required this.providers});

  final List<PaymentProviderState> providers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (providers.isEmpty) {
      return Text(
        'No payment provider state was published.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final provider in providers)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  provider.enabled
                      ? Icons.check_circle_outline
                      : Icons.schedule_outlined,
                  size: 20,
                  color: provider.enabled
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(provider.label)),
                Text(
                  provider.stateLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: provider.enabled
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class CheckoutProvidersCard extends ConsumerStatefulWidget {
  const CheckoutProvidersCard({super.key});

  @override
  ConsumerState<CheckoutProvidersCard> createState() =>
      _CheckoutProvidersCardState();
}

class _CheckoutProvidersCardState extends ConsumerState<CheckoutProvidersCard> {
  PublicCheckoutConfig? _config;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await ref
        .read(sharedDocumentsRepositoryProvider)
        .checkoutConfig();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _config = result.valueOrNull;
      _error = result.failureOrNull?.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final config = _config;
    return SectionCard(
      key: const Key('checkout-providers-card'),
      icon: Icons.payments_outlined,
      title: 'How you can pay',
      subtitle: 'Live payment provider state from LeadTend',
      child: _loading
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Loading payment provider state…',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : config == null
          ? Row(
              children: [
                Expanded(
                  child: Text(
                    _error ?? 'Could not load payment provider state.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(onPressed: _load, child: const Text('Retry')),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PaymentProviderRows(providers: config.providers),
                const SizedBox(height: 8),
                Text(
                  config.anyProviderEnabled
                      ? 'Payment is confirmed only by the provider '
                            'webhook — an invoice is paid when LeadTend '
                            'marks it paid, not when a payment starts.'
                      : 'No online payment provider is live right now. '
                            'When you place an order, LeadTend will '
                            'confirm how to pay before anything is '
                            'charged.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}
