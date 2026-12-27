import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';

/// Providers below are only watched by pages after the matching view
/// permission check, so a session without opportunities.view /
/// pipeline_stages.view fetches nothing.
final class PipelineFilter extends Notifier<(String, String?)> {
  @override
  (String, String?) build() => ('', null);
  void setSearch(String value) => state = (value, state.$2);
  void setStatus(String? value) => state = (state.$1, value);
}

final opportunityFilterProvider =
    NotifierProvider<PipelineFilter, (String, String?)>(PipelineFilter.new);

final opportunitiesProvider = FutureProvider<Page<Opportunity>>((ref) async {
  final (search, status) = ref.watch(opportunityFilterProvider);
  final result = await ref
      .watch(pipelineRepositoryProvider)
      .opportunities(search: search.isEmpty ? null : search, status: status);
  return result.fold((page) => page, (failure) => throw failure);
});

final opportunityDetailProvider = FutureProvider.family<Opportunity, String>((
  ref,
  id,
) async {
  final result = await ref.watch(pipelineRepositoryProvider).opportunity(id);
  return result.fold((opportunity) => opportunity, (failure) => throw failure);
});

final opportunityHistoryProvider =
    FutureProvider.family<List<OpportunityHistoryEntry>, String>((
      ref,
      id,
    ) async {
      final result = await ref
          .watch(pipelineRepositoryProvider)
          .opportunityHistory(id);
      return result.fold((history) => history, (failure) => throw failure);
    });

final pipelineStagesProvider = FutureProvider<List<PipelineStage>>((ref) async {
  final result = await ref.watch(pipelineRepositoryProvider).stages();
  return result.fold((stages) => stages, (failure) => throw failure);
});

/// Unwraps a thrown [Failure] from the providers above for ErrorState.
Failure pipelineFailure(Object error) => error is Failure
    ? error
    : const ServerFailure('Something went wrong. Please try again.');
