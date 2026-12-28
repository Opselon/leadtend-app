import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';

/// The provider is only watched after the page's
/// `sender_profiles.view` check, so a session without that
/// key (a customer, or manage-without-view) fetches nothing.
/// It is keyed to the active workspace and autoDispose:
/// switching workspace/account rebuilds it and leaving the
/// page drops the staff data entirely. Profiles are never
/// cached offline.
String? _workspaceId(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.workspace.id));

final class SenderProfilesState {
  const SenderProfilesState({
    this.profiles = const [],
    this.channel,
    this.loading = false,
    this.loaded = false,
    this.failure,
  });
  final List<SenderProfile> profiles;

  /// Active server-side channel filter; null means all
  /// channels.
  final String? channel;
  final bool loading;

  /// True once a list load has succeeded in this workspace; a
  /// later refresh failure keeps the loaded profiles visible.
  final bool loaded;
  final Failure? failure;
}

final class SenderProfilesNotifier extends Notifier<SenderProfilesState> {
  /// Bumped on every rebuild (workspace/account switch), so an
  /// in-flight load or write continuation from the previous
  /// workspace is discarded instead of repopulating the page
  /// with another tenant's profiles or refreshing the new
  /// workspace for a write that landed in the old one.
  int _workspaceGeneration = 0;

  /// Bumped on every list request, so a superseded load
  /// cannot overwrite a newer one.
  int _loadSequence = 0;

  @override
  SenderProfilesState build() {
    _workspaceId(ref);
    _workspaceGeneration++;
    // Lazy: build only runs when the gated page watches this
    // provider. Deferred so the load does not set state during
    // the provider build itself.
    scheduleMicrotask(load);
    return const SenderProfilesState(loading: true);
  }

  Future<void> load({String? channel}) async {
    if (!ref.mounted) return;
    final generation = _workspaceGeneration;
    final sequence = ++_loadSequence;
    final filter = channel ?? state.channel;
    state = SenderProfilesState(
      profiles: state.profiles,
      channel: filter,
      loading: true,
      loaded: state.loaded,
    );
    final result = await ref
        .read(senderProfilesRepositoryProvider)
        .list(channel: filter);
    if (!ref.mounted ||
        generation != _workspaceGeneration ||
        sequence != _loadSequence) {
      return;
    }
    result.fold(
      (profiles) => state = SenderProfilesState(
        profiles: profiles,
        channel: filter,
        loaded: true,
      ),
      (failure) => state = SenderProfilesState(
        profiles: state.profiles,
        channel: filter,
        loaded: state.loaded,
        failure: failure,
      ),
    );
  }

  /// Switches the server-side channel filter (null = all).
  Future<void> setChannel(String? channel) async {
    if (!ref.mounted) return;
    state = SenderProfilesState(
      profiles: state.profiles,
      channel: channel,
      loading: state.loading,
      loaded: state.loaded,
      failure: state.failure,
    );
    await load();
  }

  /// Creates a profile. On success the list reloads under the
  /// current filter so the page shows exactly what the server
  /// stored; a manage-without-view session never watches this
  /// provider and calls the repository directly instead.
  Future<Result<SenderProfile>> create(SenderProfileInput input) async {
    final generation = _workspaceGeneration;
    final result = await ref
        .read(senderProfilesRepositoryProvider)
        .create(input);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    if (result.isOk) await load();
    return result;
  }

  /// Updates a profile (full replace). Reloads only after the
  /// server confirms.
  Future<Result<SenderProfile>> update(
    String id,
    SenderProfileInput input,
  ) async {
    final generation = _workspaceGeneration;
    final result = await ref
        .read(senderProfilesRepositoryProvider)
        .update(id, input);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    if (result.isOk) await load();
    return result;
  }

  /// Deletes a profile. The list reloads only after the
  /// server confirms (204); a failure leaves the loaded
  /// profiles untouched and is returned for verbatim display.
  Future<Result<void>> delete(String id) async {
    final generation = _workspaceGeneration;
    final result = await ref.read(senderProfilesRepositoryProvider).delete(id);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    if (result.isOk) await load();
    return result;
  }
}

final senderProfilesProvider =
    NotifierProvider.autoDispose<SenderProfilesNotifier, SenderProfilesState>(
      SenderProfilesNotifier.new,
    );
