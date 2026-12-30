import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';

Future<T> _unwrap<T>(Future<Result<T>> future) async {
  final result = await future;
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
}

final biMetricsProvider = FutureProvider.autoDispose<List<BiMetric>>(
  (ref) => _unwrap(ref.watch(biRepositoryProvider).metrics()),
);

final kpiValuesProvider = FutureProvider.autoDispose<List<KpiValue>>(
  (ref) => _unwrap(ref.watch(biRepositoryProvider).kpiValues()),
);

final kpiDefinitionsProvider = FutureProvider.autoDispose<KpiDefinitionList>(
  (ref) => _unwrap(ref.watch(biRepositoryProvider).kpiDefinitions()),
);

final kpiLibraryProvider = FutureProvider.autoDispose<List<KpiLibraryItem>>(
  (ref) => _unwrap(ref.watch(biRepositoryProvider).library()),
);

final biDashboardsProvider = FutureProvider.autoDispose<List<BiDashboard>>(
  (ref) => _unwrap(ref.watch(biRepositoryProvider).dashboards()),
);

final biReportsProvider = FutureProvider.autoDispose<List<BiReport>>(
  (ref) => _unwrap(ref.watch(biRepositoryProvider).reports()),
);

final biReportRunsProvider = FutureProvider.autoDispose
    .family<List<BiReportRun>, String>(
      (ref, id) => _unwrap(ref.watch(biRepositoryProvider).reportRuns(id)),
    );

typedef BiSeriesArgs = ({String metric, int days});

final biSeriesProvider = FutureProvider.autoDispose
    .family<BiSeries, BiSeriesArgs>(
      (ref, args) => _unwrap(
        ref
            .watch(biRepositoryProvider)
            .series(metric: args.metric, days: args.days),
      ),
    );

typedef BiForecastArgs = ({String metric, int days, int horizon});

final biForecastProvider = FutureProvider.autoDispose
    .family<BiForecast, BiForecastArgs>(
      (ref, args) => _unwrap(
        ref
            .watch(biRepositoryProvider)
            .forecast(
              metric: args.metric,
              days: args.days,
              horizon: args.horizon,
            ),
      ),
    );

final usageSummaryProvider = FutureProvider.autoDispose
    .family<UsageSummary, int>(
      (ref, days) =>
          _unwrap(ref.watch(biRepositoryProvider).usageSummary(days: days)),
    );

final kpiHistoryProvider = FutureProvider.autoDispose
    .family<KpiHistory, String>(
      (ref, id) => _unwrap(ref.watch(biRepositoryProvider).kpiHistory(id)),
    );
