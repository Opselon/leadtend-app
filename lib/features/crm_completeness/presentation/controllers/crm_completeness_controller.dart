import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';

/// Providers are only watched after the caller's permission
/// check, so a session without the matching key fetches
/// nothing. Each watches the active workspace id and is
/// autoDispose: switching workspace/account rebuilds it and
/// leaving the page drops the staff data entirely. Nothing is
/// cached offline.
String? _workspaceId(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.workspace.id));

Future<T> _unwrap<T>(Future<Result<T>> future) async {
  final result = await future;
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
}

typedef DefinitionsArgs = ({String? entityType, bool includeArchived});

final customFieldDefinitionsProvider = FutureProvider.autoDispose
    .family<List<CustomFieldDefinition>, DefinitionsArgs>((ref, args) {
      _workspaceId(ref);
      return _unwrap(
        ref
            .watch(crmCompletenessRepositoryProvider)
            .listDefinitions(
              entityType: args.entityType,
              includeArchived: args.includeArchived,
            ),
      );
    });

typedef RecordArgs = ({String entityType, String entityId});

final customFieldValuesProvider = FutureProvider.autoDispose
    .family<CustomFieldValues, RecordArgs>((ref, args) {
      _workspaceId(ref);
      return _unwrap(
        ref
            .watch(crmCompletenessRepositoryProvider)
            .values(args.entityType, args.entityId),
      );
    });

typedef TimelineArgs = ({
  String entityType,
  String entityId,
  String kindsKey,
  int offset,
});

final crmTimelineProvider = FutureProvider.autoDispose
    .family<Page<CrmTimelineEntry>, TimelineArgs>((ref, args) {
      _workspaceId(ref);
      return _unwrap(
        ref
            .watch(crmCompletenessRepositoryProvider)
            .timeline(
              args.entityType,
              args.entityId,
              kinds: args.kindsKey.isEmpty
                  ? const []
                  : args.kindsKey.split(','),
              offset: args.offset,
            ),
      );
    });

final crmExportsProvider = FutureProvider.autoDispose
    .family<Page<CrmExportRecord>, int>((ref, offset) {
      _workspaceId(ref);
      return _unwrap(
        ref.watch(crmCompletenessRepositoryProvider).exports(offset: offset),
      );
    });

/// Saved views (wave 62): shared + own private, optionally
/// filtered by entity type. Only watched after the caller's
/// `crm.views.view` check.
final savedViewsProvider = FutureProvider.autoDispose
    .family<List<SavedView>, String?>((ref, entityType) {
      _workspaceId(ref);
      return _unwrap(
        ref
            .watch(crmCompletenessRepositoryProvider)
            .listViews(entityType: entityType),
      );
    });
