// Step-up prompt with exactly one retry for sensitive
// operations mutations (team/roles, pricing, invoices,
// payments).
//
// Reason: the backend step-up gate (middleware
// `requires_step_up`) covers those families, answering
// `step_up_required` when the session's re-authentication
// is stale; the mutation must prompt for proof and retry
// once instead of dead-ending.
// Dependencies: the shared core step-up retry
// (core/design_system/step_up_retry.dart) and the
// operations repository `stepUp` endpoint
// (POST /auth/step-up); the proof is sent once, never
// stored, and a cancelled prompt does not retry.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/step_up_retry.dart'
    as core_step_up;
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:material_ui/material_ui.dart';

/// Runs [action]; on `step_up_required`, prompts for proof
/// (explaining [reason]) and retries exactly once.
Future<Result<T>> runWithStepUpRetry<T>(
  BuildContext context,
  WidgetRef ref, {
  required String reason,
  required Future<Result<T>> Function() action,
}) {
  return core_step_up.runWithStepUpRetry<T>(
    context,
    reason: reason,
    stepUp: ref.read(operationsRepositoryProvider).stepUp,
    action: action,
  );
}
