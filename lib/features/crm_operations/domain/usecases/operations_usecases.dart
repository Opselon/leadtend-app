import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';

/// Open tasks sorted overdue-first, then by due date. Pure Dart.
List<CrmTask> sortedOpenTasks(List<CrmTask> tasks) {
  final open = tasks.where((t) => t.isOpen).toList()
    ..sort((a, b) {
      if (a.isOverdue != b.isOverdue) return a.isOverdue ? -1 : 1;
      final aDue = a.dueAt;
      final bDue = b.dueAt;
      if (aDue == null && bDue == null) return 0;
      if (aDue == null) return 1;
      if (bDue == null) return -1;
      return aDue.compareTo(bDue);
    });
  return open;
}
