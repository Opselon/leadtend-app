import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';

/// Pure client-side mirrors of the server's definition/value
/// rules, used only to give immediate feedback in editors. The
/// server stays the boundary: its 422 message is always shown
/// verbatim when it disagrees.

/// Key rule: 2–48 chars of lowercase letters, digits and
/// underscores, starting with a letter.
bool isValidCustomFieldKey(String key) =>
    RegExp(r'^[a-z][a-z0-9_]{1,47}$').hasMatch(key);

/// Splits the editor's one-option-per-line text into the
/// option list (trimmed, blanks dropped, order kept).
List<String> parseCustomFieldOptions(String text) => text
    .split('\n')
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty)
    .toList();

/// Human display of one stored typed value. Null (unset)
/// renders as an em dash; lists join with commas.
String displayCustomFieldValue(Object? value) {
  if (value == null) return '—';
  if (value is bool) return value ? 'Yes' : 'No';
  if (value is List) return value.map((e) => '$e').join(', ');
  if (value is num) {
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }
  return value.toString();
}

/// Parses one editor text field into the typed JSON value for
/// [definition]. Empty text means clear (null), except for
/// boolean/select/multi_select which are edited with pickers
/// and never reach here. Returns `(value, null)` on success
/// or `(null, message)` when the text cannot be that type;
/// deeper rules (URL host, email shape, phone digits, real
/// calendar date) stay server-validated verbatim.
(Object?, String?) parseCustomFieldTextValue(
  CustomFieldDefinition definition,
  String text,
) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return (null, null);
  switch (definition.fieldType) {
    case 'number':
      final number = num.tryParse(trimmed);
      if (number == null || !number.isFinite) {
        return (null, '${definition.label} must be a number.');
      }
      return (number, null);
    case 'date':
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) {
        return (null, '${definition.label} must be a YYYY-MM-DD date.');
      }
      return (trimmed, null);
    default:
      return (trimmed, null);
  }
}

/// Whether [view] may be edited/deleted by a session holding
/// `crm.views.manage` at [manageScope] (`all`/`assigned`/
/// `own`, null when the key is absent), mirroring the
/// backend's `require_view_editable`: the owner may edit a
/// private view with any manage scope and a shared view only
/// at all scope; a non-owner may edit a shared view only at
/// all scope. The server stays the boundary.
bool canEditSavedView(
  SavedView view, {
  required String? currentUserId,
  required String? manageScope,
}) {
  if (manageScope == null) return false;
  final allScope = manageScope == 'all';
  if (view.ownerUserId == currentUserId) {
    return !view.shared || allScope;
  }
  return view.shared && allScope;
}

/// Human summary of a saved view's definition for list rows:
/// filter count, pinned columns and sort, or an honest
/// "no filters" when the definition is empty. Never invents
/// values the server did not store.
String describeSavedView(SavedView view) {
  final parts = <String>[
    if (view.filters.isEmpty)
      'No filters'
    else
      '${view.filters.length} filter${view.filters.length == 1 ? '' : 's'}',
    if (view.columns.isNotEmpty)
      '${view.columns.length} column${view.columns.length == 1 ? '' : 's'}',
    if (view.sortField != null)
      'sort ${view.sortField} ${view.sortDirection ?? ''}'.trim(),
  ];
  return parts.join(' · ');
}
