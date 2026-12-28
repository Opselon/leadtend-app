import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';

/// The provider is only watched after the page's
/// `templates.view` check, so a session without that key (a
/// customer, or manage-without-view) fetches nothing. It is
/// keyed to the active workspace and autoDispose: switching
/// workspace/account rebuilds it and leaving the page drops the
/// staff data entirely. Templates are never cached offline.
String? _workspaceId(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.workspace.id));

final class EmailTemplatesState {
  const EmailTemplatesState({
    this.templates = const [],
    this.loading = false,
    this.loaded = false,
    this.failure,
  });
  final List<EmailTemplate> templates;
  final bool loading;

  /// True once a list load has succeeded in this workspace; a
  /// later refresh failure keeps the loaded list visible.
  final bool loaded;
  final Failure? failure;
}

final class EmailTemplatesNotifier extends Notifier<EmailTemplatesState> {
  /// Bumped on every rebuild (workspace/account switch), so an
  /// in-flight list load or create/update/delete continuation
  /// from the previous workspace is discarded instead of
  /// repopulating the page with another tenant's templates.
  int _workspaceGeneration = 0;

  /// Bumped on every list load, so a superseded load cannot
  /// overwrite a newer one.
  int _loadSequence = 0;

  @override
  EmailTemplatesState build() {
    _workspaceId(ref);
    _workspaceGeneration++;
    // Lazy: build only runs when the gated page watches this
    // provider. Deferred so the load does not set state during
    // the provider build itself.
    scheduleMicrotask(load);
    return const EmailTemplatesState(loading: true);
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    final generation = _workspaceGeneration;
    final sequence = ++_loadSequence;
    state = EmailTemplatesState(
      templates: state.templates,
      loading: true,
      loaded: state.loaded,
    );
    final result = await ref.read(emailTemplatesRepositoryProvider).list();
    if (!ref.mounted ||
        generation != _workspaceGeneration ||
        sequence != _loadSequence) {
      return;
    }
    result.fold(
      (templates) =>
          state = EmailTemplatesState(templates: templates, loaded: true),
      (failure) => state = EmailTemplatesState(
        templates: state.templates,
        loaded: state.loaded,
        failure: failure,
      ),
    );
  }

  Future<Result<EmailTemplate>> create(EmailTemplateInput input) async {
    final generation = _workspaceGeneration;
    final result = await ref
        .read(emailTemplatesRepositoryProvider)
        .create(input);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    result.fold(
      (template) => state = EmailTemplatesState(
        templates: [...state.templates, template],
        loaded: true,
      ),
      (_) {},
    );
    return result;
  }

  Future<Result<EmailTemplate>> update(
    String id,
    EmailTemplateInput input,
  ) async {
    final generation = _workspaceGeneration;
    final result = await ref
        .read(emailTemplatesRepositoryProvider)
        .update(id, input);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    result.fold(
      (template) => state = EmailTemplatesState(
        templates: [
          for (final existing in state.templates)
            if (existing.id == template.id) template else existing,
        ],
        loaded: state.loaded,
        failure: state.failure,
      ),
      (_) {},
    );
    return result;
  }

  Future<Result<void>> delete(String id) async {
    final generation = _workspaceGeneration;
    final result = await ref.read(emailTemplatesRepositoryProvider).delete(id);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    result.fold(
      (_) => state = EmailTemplatesState(
        templates: [
          for (final existing in state.templates)
            if (existing.id != id) existing,
        ],
        loaded: state.loaded,
        failure: state.failure,
      ),
      (_) {},
    );
    return result;
  }
}

final emailTemplatesProvider =
    NotifierProvider.autoDispose<EmailTemplatesNotifier, EmailTemplatesState>(
      EmailTemplatesNotifier.new,
    );

Failure emailTemplatesFailure(Object error) => error is Failure
    ? error
    : const ServerFailure('Something went wrong. Please try again.');
