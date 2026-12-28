import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';

/// The provider is only watched after the page's
/// `email_domain_checks.view` check, so a session without
/// that key (a customer, or manage-without-view) fetches
/// nothing. It is keyed to the active workspace and
/// autoDispose: switching workspace/account rebuilds it and
/// leaving the page drops the staff data entirely. Checks are
/// never cached offline.
String? _workspaceId(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.workspace.id));

final class EmailDomainChecksState {
  const EmailDomainChecksState({
    this.checks = const [],
    this.checklist = const [],
    this.loading = false,
    this.loaded = false,
    this.failure,
  });
  final List<EmailDomainCheck> checks;

  /// Server checklist strings, verbatim.
  final List<String> checklist;
  final bool loading;

  /// True once a list load has succeeded in this workspace; a
  /// later refresh failure keeps the loaded checks visible.
  final bool loaded;
  final Failure? failure;
}

final class EmailDomainChecksNotifier extends Notifier<EmailDomainChecksState> {
  /// Bumped on every rebuild (workspace/account switch), so an
  /// in-flight load or write continuation from the previous
  /// workspace is discarded instead of repopulating the page
  /// with another tenant's checks or refreshing the new
  /// workspace for a write that landed in the old one.
  int _workspaceGeneration = 0;

  /// Bumped on every list request, so a superseded load
  /// cannot overwrite a newer one.
  int _loadSequence = 0;

  @override
  EmailDomainChecksState build() {
    _workspaceId(ref);
    _workspaceGeneration++;
    // Lazy: build only runs when the gated page watches this
    // provider. Deferred so the load does not set state during
    // the provider build itself.
    scheduleMicrotask(load);
    return const EmailDomainChecksState(loading: true);
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    final generation = _workspaceGeneration;
    final sequence = ++_loadSequence;
    state = EmailDomainChecksState(
      checks: state.checks,
      checklist: state.checklist,
      loading: true,
      loaded: state.loaded,
    );
    final result = await ref.read(emailDomainChecksRepositoryProvider).list();
    if (!ref.mounted ||
        generation != _workspaceGeneration ||
        sequence != _loadSequence) {
      return;
    }
    result.fold(
      (list) => state = EmailDomainChecksState(
        checks: list.checks,
        checklist: list.checklist,
        loaded: true,
      ),
      (failure) => state = EmailDomainChecksState(
        checks: state.checks,
        checklist: state.checklist,
        loaded: state.loaded,
        failure: failure,
      ),
    );
  }

  /// Records a check (upsert, full replace). On success the
  /// list reloads so the page shows exactly what the server
  /// stored; a manage-without-view session never watches this
  /// provider and calls the repository directly instead.
  Future<Result<EmailDomainCheck>> record(EmailDomainCheckInput input) async {
    final generation = _workspaceGeneration;
    final result = await ref
        .read(emailDomainChecksRepositoryProvider)
        .record(input);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    if (result.isOk) await load();
    return result;
  }

  /// Deletes a recorded check. The list reloads only after
  /// the server confirms (204); a failure leaves the loaded
  /// checks untouched and is returned for verbatim display.
  Future<Result<void>> delete(String id) async {
    final generation = _workspaceGeneration;
    final result = await ref
        .read(emailDomainChecksRepositoryProvider)
        .delete(id);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    if (result.isOk) await load();
    return result;
  }
}

final emailDomainChecksProvider =
    NotifierProvider.autoDispose<
      EmailDomainChecksNotifier,
      EmailDomainChecksState
    >(EmailDomainChecksNotifier.new);
