import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/presentation/controllers/directory_controller.dart';
import 'package:leadtend_app/features/crm_directory/presentation/widgets/directory_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Contact points for one contact/account. Values are contact-field
/// data: without `fields.lead.contact.view` nothing is fetched and an
/// honest explanation renders instead (the server also masks them).
/// Writes additionally need the owner's update permission.
class ContactPointsSection extends ConsumerWidget {
  const ContactPointsSection({
    super.key,
    required this.target,
    required this.ownerId,
  });
  final DirectoryTarget target;
  final String ownerId;

  String get _updatePerm => target == DirectoryTarget.contact
      ? Perm.contactsUpdate
      : Perm.accountsUpdate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.leadContactView)) {
      return const SectionCard(
        title: 'Contact points',
        child: Text(
          'Contact values are hidden for your role. '
          'They require the contact-field permission.',
        ),
      );
    }
    final canWrite = caps.has(_updatePerm);
    final async = ref.watch(contactPointsProvider((target, ownerId)));
    return SectionCard(
      title: 'Contact points',
      trailing: canWrite
          ? IconButton(
              tooltip: 'Add contact point',
              icon: const Icon(Icons.add),
              onPressed: () => _add(context, ref),
            )
          : null,
      child: async.when(
        loading: () => const LoadingState(label: 'Loading contact points…'),
        error: (error, _) => ErrorState(
          failure: asFailure(error),
          onRetry: () =>
              ref.invalidate(contactPointsProvider((target, ownerId))),
        ),
        data: (points) {
          if (points.isEmpty) {
            return const Text('No contact points yet.');
          }
          return Column(
            children: [
              for (final point in points)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_channelIcon(point.channel)),
                  title: SelectableText(point.value),
                  subtitle: Text(
                    [
                      Fmt.humanize(point.channel),
                      if (point.isPrimary) 'Primary',
                      if (point.isVerified) 'Verified',
                      if (point.doNotContact) 'Do not contact',
                    ].join(' · '),
                  ),
                  trailing: canWrite
                      ? PopupMenuButton<String>(
                          tooltip: 'Contact point actions',
                          onSelected: (action) =>
                              _act(context, ref, point, action),
                          itemBuilder: (context) => [
                            if (!point.isPrimary)
                              const PopupMenuItem(
                                value: 'primary',
                                child: Text('Make primary'),
                              ),
                            PopupMenuItem(
                              value: 'dnc',
                              child: Text(
                                point.doNotContact
                                    ? 'Allow contact'
                                    : 'Do not contact',
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ],
                        )
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }

  IconData _channelIcon(String channel) => switch (channel) {
    'email' => Icons.mail_outline,
    'phone' || 'mobile' => Icons.phone_outlined,
    'website' => Icons.language_outlined,
    _ => Icons.alternate_email_outlined,
  };

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final added = await showContactPointForm(
      context,
      onSubmit: (draft) async {
        final result = await ref
            .read(directoryRepositoryProvider)
            .createContactPoint(target, ownerId, draft);
        return result.failureOrNull;
      },
    );
    if (added) ref.invalidate(contactPointsProvider((target, ownerId)));
  }

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    DirectoryContactPoint point,
    String action,
  ) async {
    final repo = ref.read(directoryRepositoryProvider);
    if (action == 'delete') {
      final confirmed = await confirmDialog(
        context,
        title: 'Delete contact point?',
        message: '${Fmt.humanize(point.channel)}: ${point.value}',
        confirmLabel: 'Delete',
        destructive: true,
      );
      if (!confirmed || !context.mounted) return;
      final result = await repo.deleteContactPoint(target, ownerId, point.id);
      if (!context.mounted) return;
      result.fold(
        (_) => ref.invalidate(contactPointsProvider((target, ownerId))),
        (failure) => showSnack(context, failure.message),
      );
      return;
    }
    final result = await repo.updateContactPoint(
      target,
      ownerId,
      point.id,
      isPrimary: action == 'primary' ? true : null,
      doNotContact: action == 'dnc' ? !point.doNotContact : null,
    );
    if (!context.mounted) return;
    result.fold(
      (_) => ref.invalidate(contactPointsProvider((target, ownerId))),
      (failure) => showSnack(context, failure.message),
    );
  }
}
