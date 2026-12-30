import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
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

/// How long an approval item has been waiting, bucketed like the server's
/// approval-aging summary (<1d, 1–3d, 3–7d, >7d).
enum WaitingBucket { underOneDay, days1To3, days3To7, over7Days, unknown }

WaitingBucket waitingBucket(DateTime? createdAt, {DateTime? now}) {
  if (createdAt == null) return WaitingBucket.unknown;
  final age = (now ?? DateTime.now()).difference(createdAt);
  if (age.isNegative || age < const Duration(days: 1)) {
    return WaitingBucket.underOneDay;
  }
  if (age < const Duration(days: 3)) return WaitingBucket.days1To3;
  if (age < const Duration(days: 7)) return WaitingBucket.days3To7;
  return WaitingBucket.over7Days;
}

/// Human waiting label derived only from the server `created_at`.
/// Returns null when the timestamp is missing — never invented.
String? waitingLabel(DateTime? createdAt, {DateTime? now}) {
  if (createdAt == null) return null;
  final age = (now ?? DateTime.now()).difference(createdAt);
  if (age.isNegative || age < const Duration(hours: 1)) {
    return 'Waiting <1h';
  }
  if (age < const Duration(days: 1)) return 'Waiting ${age.inHours}h';
  if (age < const Duration(days: 2)) return 'Waiting 1 day';
  return 'Waiting ${age.inDays} days';
}

/// Client-side filter over the loaded queue page. The API filters by kind
/// server-side; status and free-text search have no server parameters, so
/// they apply to loaded items only (the UI says so honestly).
List<ApprovalItem> filterApprovals(
  List<ApprovalItem> items, {
  String? status,
  String query = '',
}) {
  final needle = query.trim().toLowerCase();
  return items
      .where((item) {
        if (status != null && item.status != status) return false;
        if (needle.isEmpty) return true;
        final haystack = [
          item.businessName,
          item.title ?? '',
          item.excerpt ?? '',
          item.kind,
          item.status ?? '',
        ].join(' ').toLowerCase();
        return haystack.contains(needle);
      })
      .toList(growable: false);
}

/// Distinct statuses present in the loaded items, sorted for stable chips.
List<String> approvalStatuses(List<ApprovalItem> items) {
  final statuses = <String>{
    for (final item in items)
      if (item.status != null) item.status!,
  }.toList()..sort();
  return statuses;
}

/// Groups items by kind in known-kind order; unknown kinds keep their
/// first-seen order after the known ones. Empty groups are omitted.
List<(String, List<ApprovalItem>)> groupApprovalsByKind(
  List<ApprovalItem> items,
) {
  final byKind = <String, List<ApprovalItem>>{};
  for (final item in items) {
    byKind.putIfAbsent(item.kind, () => []).add(item);
  }
  final orderedKinds = [
    for (final kind in ApprovalKind.known)
      if (byKind.containsKey(kind)) kind,
    for (final kind in byKind.keys)
      if (!ApprovalKind.known.contains(kind)) kind,
  ];
  return [for (final kind in orderedKinds) (kind, byKind[kind]!)];
}

/// Selection left after a bulk decision: succeeded items leave the queue,
/// failed items stay selected so the reviewer can retry or inspect them.
Set<ApprovalRef> selectionAfterBulk(
  Set<ApprovalRef> selection,
  BulkApprovalResult result,
) {
  final succeeded = {
    for (final item in result.results)
      if (item.ok) item.ref,
  };
  return selection.difference(succeeded);
}

/// Builds a `PATCH /api/v1/tasks/{id}` body (`PatchTaskRequest`)
/// with only the fields that actually changed — omitted fields are
/// unchanged server-side, so an untouched field is never sent.
/// Assignee/lead reassignment is deliberately not offered here.
/// Notes cleared to empty are sent as `''` (null would mean
/// "unchanged", so clearing must be explicit). `completed` true
/// completes, false reopens; it is sent only on a real transition.
({JsonMap? body, String? error}) buildTaskPatch({
  required CrmTask original,
  required String title,
  required String notes,
  required DateTime? dueAt,
  required bool completed,
}) {
  final trimmedTitle = title.trim();
  if (trimmedTitle.isEmpty) {
    return (body: null, error: 'Title is required.');
  }
  if (dueAt == null) {
    return (body: null, error: 'A due date is required.');
  }
  final body = <String, Object?>{};
  if (trimmedTitle != original.title) body['title'] = trimmedTitle;
  final trimmedNotes = notes.trim();
  if (trimmedNotes != (original.notes ?? '')) body['notes'] = trimmedNotes;
  final originalDue = original.dueAt;
  if (originalDue == null || !dueAt.isAtSameMomentAs(originalDue)) {
    body['due_at'] = dueAt.toUtc().toIso8601String();
  }
  if (completed == original.isOpen) body['completed'] = completed;
  if (body.isEmpty) {
    return (body: null, error: 'Nothing to change.');
  }
  return (body: body, error: null);
}

/// Exact delete permission that gates restoring one trash entity
/// type (rbac_guard: restore uses the entity's delete key).
/// Unknown types return null — no restore control is offered.
String? restorePermissionFor(String entityType) => switch (entityType) {
  TrashEntityType.lead => Perm.leadsDelete,
  TrashEntityType.account => Perm.accountsDelete,
  TrashEntityType.contact => Perm.contactsDelete,
  TrashEntityType.task => Perm.tasksDelete,
  _ => null,
};
