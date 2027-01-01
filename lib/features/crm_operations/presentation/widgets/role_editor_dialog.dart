import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/step_up_retry.dart';
import 'package:material_ui/material_ui.dart';

/// Create/edit a custom workspace role (roles.manage). The permission
/// catalog is fetched from the server only when this dialog opens;
/// grants must be a subset of the caller's own permissions — the
/// server enforces that and its error is shown verbatim. System roles
/// never reach this editor (immutable server-side).
Future<bool> showRoleEditorDialog(
  BuildContext context,
  WidgetRef ref, {
  WorkspaceRole? existing,
}) async {
  final name = TextEditingController(text: existing?.displayName ?? '');
  final description = TextEditingController(text: existing?.description ?? '');
  final search = TextEditingController();
  final grants = <String, String>{
    for (final grant in existing?.permissions ?? const <RoleGrant>[])
      grant.key: grant.scope,
  };
  List<PermissionCatalogItem>? catalog;
  Failure? catalogFailure;
  var catalogStarted = false;

  Future<void> loadCatalog(StateSetter setDialogState) async {
    final result = await ref
        .read(operationsRepositoryProvider)
        .permissionCatalog();
    result.fold(
      (items) => catalog = items,
      (failure) => catalogFailure = failure,
    );
    setDialogState(() {});
  }

  final saved = await showAdminFormDialog(
    context,
    title: existing == null ? 'New custom role' : 'Edit role',
    submitLabel: existing == null ? 'Create role' : 'Save role',
    onDispose: () {
      name.dispose();
      description.dispose();
      search.dispose();
    },
    builder: () => StatefulBuilder(
      builder: (context, setDialogState) {
        if (!catalogStarted) {
          // Kick off exactly one catalog fetch when the editor opens.
          catalogStarted = true;
          Future.microtask(() => loadCatalog(setDialogState));
        }
        final query = search.text.trim().toLowerCase();
        final items = (catalog ?? const <PermissionCatalogItem>[])
            .where(
              (item) =>
                  query.isEmpty ||
                  item.key.toLowerCase().contains(query) ||
                  item.label.toLowerCase().contains(query) ||
                  item.category.toLowerCase().contains(query),
            )
            .toList(growable: false);
        final categories = <String, List<PermissionCatalogItem>>{};
        for (final item in items) {
          categories.putIfAbsent(item.category, () => []).add(item);
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: name,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Role name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: description,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Permissions (${grants.length} selected)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            const Text(
              'Grants cannot exceed your own permissions; the server '
              'rejects anything beyond them.',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: search,
              decoration: const InputDecoration(
                labelText: 'Search permissions',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setDialogState(() {}),
            ),
            const SizedBox(height: 8),
            if (catalogFailure != null)
              NoticeBanner(message: catalogFailure!.message, isError: true)
            else if (catalog == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No permissions match the search.'),
              )
            else
              SizedBox(
                height: 320,
                child: ListView(
                  children: [
                    for (final entry in categories.entries) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                        child: Text(
                          entry.key,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                      for (final item in entry.value)
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: grants.containsKey(item.key),
                          title: Text(item.label),
                          subtitle: Text(
                            '${item.key}'
                            '${item.sensitive ? ' · sensitive' : ''}'
                            '${item.description == null ? '' : '\n${item.description}'}',
                          ),
                          secondary:
                              grants.containsKey(item.key) &&
                                  item.supportedScopes.length > 1
                              ? DropdownButton<String>(
                                  value: grants[item.key],
                                  items: [
                                    for (final scope in item.supportedScopes)
                                      DropdownMenuItem(
                                        value: scope,
                                        child: Text(scope),
                                      ),
                                  ],
                                  onChanged: (scope) {
                                    if (scope == null) return;
                                    setDialogState(
                                      () => grants[item.key] = scope,
                                    );
                                  },
                                )
                              : null,
                          onChanged: (checked) {
                            setDialogState(() {
                              if (checked == true) {
                                grants[item.key] =
                                    item.supportedScopes.contains('all')
                                    ? 'all'
                                    : (item.supportedScopes.isEmpty
                                          ? 'all'
                                          : item.supportedScopes.first);
                              } else {
                                grants.remove(item.key);
                              }
                            });
                          },
                        ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    ),
    onSubmit: () async {
      if (name.text.trim().isEmpty) {
        return const ValidationFailure('Role name is required.');
      }
      final permissions = [
        for (final entry in grants.entries)
          RoleGrant({'key': entry.key, 'scope': entry.value}),
      ];
      final repo = ref.read(operationsRepositoryProvider);
      final result = await runWithStepUpRetry(
        context,
        ref,
        reason: existing == null ? 'Creating a role' : 'Editing a role',
        action: () => existing == null
            ? repo.createRole(
                displayName: name.text,
                description: description.text,
                permissions: permissions,
              )
            : repo.updateRole(
                existing.id,
                displayName: name.text,
                description: description.text,
                permissions: permissions,
              ),
      );
      return result.failureOrNull;
    },
  );
  return saved;
}
