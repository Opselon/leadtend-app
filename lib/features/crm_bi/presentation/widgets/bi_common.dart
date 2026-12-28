import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:material_ui/material_ui.dart';

/// Honest unavailable/error rendering for BI surfaces.
///
/// A 404 means the BI backend contract is not deployed on this
/// server yet (issue #58) and a 403 means the session lacks the
/// permission — both render as unavailable with the reason, never
/// as empty/zero data. Other failures keep the standard retry.
Widget biErrorState(Object error, VoidCallback onRetry) {
  if (error is NotFoundFailure) {
    return const NoticeBanner(
      message:
          'Unavailable: the BI backend (dashboards, reports, KPIs, '
          'usage) is not deployed on this server yet (issue #58). '
          'This section will show real data once the deploy lands — '
          'nothing here is estimated or placeholder.',
    );
  }
  if (error is ForbiddenFailure) {
    return const NoticeBanner(
      message:
          'Unavailable for your role: this section needs a '
          'permission your session does not hold. Ask a workspace '
          'admin if you need access.',
    );
  }
  return ErrorState(
    failure: error is Failure ? error : UnknownFailure(error.toString()),
    onRetry: onRetry,
  );
}

/// KPI value display. Missing stays missing — never zero.
String formatKpiValue(double? value, String unit) {
  if (value == null) return 'Unavailable';
  final formatted = value == value.roundToDouble()
      ? Fmt.compact(value)
      : value.toStringAsFixed(2);
  return unit.isEmpty ? formatted : '$formatted $unit';
}

String formatDelta(double? deltaPct) {
  if (deltaPct == null) return 'No previous period';
  final sign = deltaPct > 0 ? '+' : '';
  return '$sign${deltaPct.toStringAsFixed(1)}% vs previous period';
}
