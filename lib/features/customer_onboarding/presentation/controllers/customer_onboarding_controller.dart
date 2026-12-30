import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/customer_onboarding/domain/entities/onboarding.dart';

/// Onboarding state (wave 63). Watched only when the session
/// holds `customer.onboarding.view`; nothing is fetched without
/// it. Server responses are the source of truth — mutations either
/// apply the returned state ([applyServerState], needs save) or
/// [refresh] from the server; local state never invents progress.
final customerOnboardingProvider =
    AsyncNotifierProvider.autoDispose<
      CustomerOnboardingController,
      OnboardingState
    >(CustomerOnboardingController.new);

final class CustomerOnboardingController
    extends AsyncNotifier<OnboardingState> {
  @override
  Future<OnboardingState> build() => _load();

  Future<OnboardingState> _load() async {
    final result = await ref.read(customerOnboardingRepositoryProvider).state();
    final value = result.valueOrNull;
    if (value == null) throw result.failureOrNull!;
    return value;
  }

  /// Reload from the server, keeping the current state visible
  /// while the refresh is in flight.
  Future<void> refresh() async {
    state = await AsyncValue.guard(_load);
  }

  /// Apply a full state the server just returned (needs save)
  /// without an extra fetch.
  void applyServerState(OnboardingState value) {
    state = AsyncData(value);
  }
}
