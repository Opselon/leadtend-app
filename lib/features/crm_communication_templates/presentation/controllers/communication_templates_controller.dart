import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';

/// The provider is only watched after the page's
/// `templates.view` check, so a session without that key (a
/// customer, or manage-without-view) fetches nothing. It is
/// keyed to the active workspace and autoDispose: switching
/// workspace/account rebuilds it and leaving the page drops the
/// staff data entirely. Templates are never cached offline.
String? _workspaceId(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.workspace.id));

const communicationTemplatesPageSize = 50;

final class CommunicationTemplatesState {
  const CommunicationTemplatesState({
    this.templates = const [],
    this.total = 0,
    this.channelFilter,
    this.loading = false,
    this.loadingMore = false,
    this.loaded = false,
    this.failure,
  });
  final List<CommunicationTemplate> templates;

  /// Unpaginated server total for the active channel filter.
  final int total;

  /// Server-side channel filter; null means all channels.
  final String? channelFilter;
  final bool loading;
  final bool loadingMore;

  /// True once a list load has succeeded in this workspace; a
  /// later refresh failure keeps the loaded templates visible.
  final bool loaded;
  final Failure? failure;

  bool get hasMore => templates.length < total;
}

final class CommunicationTemplatesNotifier
    extends Notifier<CommunicationTemplatesState> {
  /// Bumped on every rebuild (workspace/account switch), so an
  /// in-flight load or create continuation from the previous
  /// workspace is discarded instead of repopulating the page
  /// with another tenant's templates.
  int _workspaceGeneration = 0;

  /// Bumped on every list request, so a superseded load (e.g. a
  /// channel-filter change racing a load-more) cannot overwrite
  /// a newer one.
  int _loadSequence = 0;

  @override
  CommunicationTemplatesState build() {
    _workspaceId(ref);
    _workspaceGeneration++;
    // Lazy: build only runs when the gated page watches this
    // provider. Deferred so the load does not set state during
    // the provider build itself.
    scheduleMicrotask(load);
    return const CommunicationTemplatesState(loading: true);
  }

  Future<void> load() => _fetch(append: false);

  Future<void> setChannelFilter(String? channel) async {
    if (channel == state.channelFilter && state.loaded) return;
    state = CommunicationTemplatesState(
      templates: state.templates,
      total: state.total,
      channelFilter: channel,
      loading: true,
      loaded: state.loaded,
    );
    await _fetch(append: false);
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    await _fetch(append: true);
  }

  Future<void> _fetch({required bool append}) async {
    final offset = append ? state.templates.length : 0;
    if (!ref.mounted) return;
    final generation = _workspaceGeneration;
    final sequence = ++_loadSequence;
    final channel = state.channelFilter;
    state = CommunicationTemplatesState(
      templates: state.templates,
      total: state.total,
      channelFilter: channel,
      loading: !append,
      loadingMore: append,
      loaded: state.loaded,
    );
    final result = await ref
        .read(communicationTemplatesRepositoryProvider)
        .list(channel: channel, offset: offset);
    if (!ref.mounted ||
        generation != _workspaceGeneration ||
        sequence != _loadSequence) {
      return;
    }
    result.fold(
      (page) {
        final templates = append
            ? [
                ...state.templates,
                for (final template in page.templates)
                  if (!state.templates.any(
                    (existing) => existing.id == template.id,
                  ))
                    template,
              ]
            : page.templates;
        state = CommunicationTemplatesState(
          templates: templates,
          total: page.total,
          channelFilter: channel,
          loaded: true,
        );
      },
      (failure) => state = CommunicationTemplatesState(
        templates: state.templates,
        total: state.total,
        channelFilter: channel,
        loaded: state.loaded,
        failure: failure,
      ),
    );
  }

  /// Creates a template. On success the first page reloads so
  /// the list keeps the server's name order and total; a
  /// manage-without-view session never watches this provider
  /// and calls the repository directly instead.
  Future<Result<CommunicationTemplate>> create(
    CommunicationTemplateInput input,
  ) async {
    final generation = _workspaceGeneration;
    final result = await ref
        .read(communicationTemplatesRepositoryProvider)
        .create(input);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    if (result.isOk) await load();
    return result;
  }
}

final communicationTemplatesProvider =
    NotifierProvider.autoDispose<
      CommunicationTemplatesNotifier,
      CommunicationTemplatesState
    >(CommunicationTemplatesNotifier.new);
