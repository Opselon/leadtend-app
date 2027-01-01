import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/step_up_retry.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/presentation/controllers/profile_controller.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/api_keys_section.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/data_rights_section.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/developer_insights_section.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/mfa_section.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/webhooks_section.dart';
import 'package:material_ui/material_ui.dart';

/// Sign-in & privacy: the caller's own linked identities and
/// legal/marketing consent, straight from the real backend. Consent is
/// fetched only with `legal.consent.view`; writes need
/// `legal.consent.record`. Nothing here is cached or invented — every
/// state shown is the server's, refreshed only after confirmation.
class AccountPrivacySection extends ConsumerStatefulWidget {
  const AccountPrivacySection({super.key});

  @override
  ConsumerState<AccountPrivacySection> createState() =>
      _AccountPrivacySectionState();
}

class _AccountPrivacySectionState extends ConsumerState<AccountPrivacySection> {
  bool _busy = false;

  Future<void> _unlink(LinkedIdentity identity) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Unlink ${Fmt.humanize(identity.provider)}?',
      message:
          'You will no longer be able to sign in with this '
          '${Fmt.humanize(identity.provider)} account'
          '${identity.email == null ? '' : ' (${identity.email})'}. '
          'Your LeadTend account and data stay unchanged.',
      confirmLabel: 'Unlink',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final result = await runWithStepUpRetry(
      context,
      reason: 'Unlinking a sign-in method',
      stepUp: ref.read(profileRepositoryProvider).stepUp,
      action: () =>
          ref.read(profileRepositoryProvider).unlinkIdentity(identity.provider),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(context, '${Fmt.humanize(identity.provider)} unlinked.');
      ref.invalidate(identitiesProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _acceptMandatory(ConsentStatus status) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Accept current documents?',
      message:
          'This records your acceptance of the current '
          '(${status.currentVersion ?? 'latest'}) Terms of Service, '
          'Privacy Policy and License Terms. '
          'Still missing: ${status.missing.map(Fmt.humanize).join(', ')}.',
      confirmLabel: 'Accept',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final result = await ref.read(profileRepositoryProvider).recordConsent();
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(context, 'Acceptance recorded.');
      ref.invalidate(consentProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _setMarketing(bool granted) async {
    setState(() => _busy = true);
    final result = await ref
        .read(profileRepositoryProvider)
        .recordMarketingConsent(granted);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(
        context,
        granted ? 'Marketing consent granted.' : 'Marketing consent withdrawn.',
      );
      ref.invalidate(consentProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canViewConsent = capabilities.has(Perm.legalConsentView);
    final canDataRights = capabilities.has(Perm.dataExport);
    final canApiKeys = capabilities.hasAny(const [
      Perm.developerView,
      Perm.developerManage,
    ]);
    final canRecordConsent = capabilities.has(Perm.legalConsentRecord);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Sign-in methods',
          subtitle: 'External accounts linked to your LeadTend account',
          child: ref
              .watch(identitiesProvider)
              .when(
                data: (list) => _identitiesBody(list),
                loading: () => const LoadingState(label: 'Loading sign-in…'),
                error: (error, _) => ErrorState(
                  failure: error is Failure
                      ? error
                      : UnknownFailure(error.toString()),
                  onRetry: () => ref.invalidate(identitiesProvider),
                ),
              ),
        ),
        if (canViewConsent) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Privacy & consent',
            subtitle: 'Your legal acceptances and marketing choice',
            child: ref
                .watch(consentProvider)
                .when(
                  data: (status) => _consentBody(status, canRecordConsent),
                  loading: () => const LoadingState(label: 'Loading consent…'),
                  error: (error, _) => ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () => ref.invalidate(consentProvider),
                  ),
                ),
          ),
        ],
        // Two-factor is own-account, authenticated-only: every
        // signed-in session manages it, no permission key.
        const SizedBox(height: 16),
        const MfaSection(),
        if (canDataRights) ...[
          const SizedBox(height: 16),
          const DataRightsSection(),
        ],
        if (canApiKeys) ...[
          const SizedBox(height: 16),
          const ApiKeysSection(),
          const SizedBox(height: 16),
          const WebhooksSection(),
          const SizedBox(height: 16),
          const DeveloperInsightsSection(),
        ],
      ],
    );
  }

  Widget _identitiesBody(IdentityList list) {
    if (list.identities.isEmpty) {
      return const EmptyState(
        icon: Icons.link_off_outlined,
        title: 'No linked accounts',
        message:
            'You sign in with your email and password. No external '
            'account is linked.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final identity in list.identities) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.account_circle_outlined),
            title: Text(Fmt.humanize(identity.provider)),
            subtitle: Text(
              [
                if (identity.email != null) identity.email!,
                if (identity.displayName != null) identity.displayName!,
                if (identity.lastLoginAt != null)
                  'Last sign-in ${Fmt.dateTime(identity.lastLoginAt)}',
                if (identity.createdAt != null)
                  'Linked ${Fmt.date(identity.createdAt)}',
              ].join(' · '),
            ),
            trailing: TextButton(
              key: Key('unlink-${identity.provider}'),
              onPressed: _busy || !list.canUnlink(identity)
                  ? null
                  : () => _unlink(identity),
              child: const Text('Unlink'),
            ),
          ),
          if (!list.canUnlink(identity))
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'This is your only sign-in method. Set a password '
                'before unlinking it.',
              ),
            ),
        ],
        DetailRows(
          rows: [('Password sign-in', list.hasPassword ? 'Set' : 'Not set')],
        ),
      ],
    );
  }

  Widget _consentBody(ConsentStatus status, bool canRecord) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DetailRows(
          rows: [
            ('Current document version', status.currentVersion),
            (
              'Mandatory documents',
              status.mandatoryDocuments.map(Fmt.humanize).join(', '),
            ),
            (
              'Your acceptance',
              status.consentCurrent
                  ? 'Up to date'
                  : 'Missing: ${status.missing.map(Fmt.humanize).join(', ')}',
            ),
          ],
        ),
        if (!status.consentCurrent && canRecord) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('consent-accept'),
            onPressed: _busy ? null : () => _acceptMandatory(status),
            icon: const Icon(Icons.verified_outlined),
            label: const Text('Accept current documents'),
          ),
        ],
        const SizedBox(height: 16),
        SwitchListTile(
          key: const Key('marketing-consent-switch'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Marketing emails'),
          subtitle: Text(
            status.marketingGranted
                ? 'Granted${status.marketingUpdatedAt == null ? '' : ' · ${Fmt.dateTime(status.marketingUpdatedAt)}'}'
                : 'Not granted. We only send marketing with your consent.',
          ),
          value: status.marketingGranted,
          onChanged: _busy || !canRecord ? null : _setMarketing,
        ),
        if (status.acceptances.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Acceptance history',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          for (final row in status.acceptances)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(Fmt.humanize(row.documentKey)),
              subtitle: Text(
                [
                  if (row.documentVersion != null) 'v${row.documentVersion}',
                  if (row.acceptedAt != null) Fmt.dateTime(row.acceptedAt),
                  if (row.source != null) Fmt.humanize(row.source),
                ].join(' · '),
              ),
            ),
        ],
      ],
    );
  }
}
