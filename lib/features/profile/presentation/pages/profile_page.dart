import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/profile/domain/usecases/profile_usecases.dart';
import 'package:leadtend_app/features/profile/presentation/controllers/profile_controller.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/account_privacy_section.dart';
import 'package:material_ui/material_ui.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{
    'full_name': TextEditingController(),
    'business_name': TextEditingController(),
    'job_title': TextEditingController(),
    'phone': TextEditingController(),
    'website': TextEditingController(),
    'business_address': TextEditingController(),
    'billing_address': TextEditingController(),
    'city': TextEditingController(),
    'country': TextEditingController(),
  };
  bool _seeded = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _seed(CustomerProfile profile) {
    if (_seeded) return;
    _seeded = true;
    for (final entry in _controllers.entries) {
      entry.value.text = profile.field(entry.key) ?? '';
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    final result = await ref
        .read(profileRepositoryProvider)
        .update(
          ProfileInput(
            fullName: _controllers['full_name']!.text,
            businessName: _controllers['business_name']!.text,
            jobTitle: _controllers['job_title']!.text,
            phone: _controllers['phone']!.text,
            website: _controllers['website']!.text,
            businessAddress: _controllers['business_address']!.text,
            billingAddress: _controllers['billing_address']!.text,
            city: _controllers['city']!.text,
            country: _controllers['country']!.text,
          ),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(context, 'Profile saved.');
      ref.invalidate(profileProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final session = ref.watch(sessionProvider);
    return Column(
      children: [
        const PageHeader(
          eyebrow: 'Account',
          title: 'Profile',
          subtitle: 'Your business details for orders and billing',
        ),
        Expanded(
          child: profileAsync.when(
            data: (profile) {
              _seed(profile);
              return LtRefresh(
                onRefresh: () async {
                  _seeded = false;
                  ref.invalidate(profileProvider);
                  ref.invalidate(identitiesProvider);
                  ref.invalidate(consentProvider);
                  ref.invalidate(apiKeysProvider);
                  ref.invalidate(webhookEndpointsProvider);
                  ref.invalidate(mfaStatusProvider);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  children: [
                    PageBody(
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SectionCard(
                              title: session?.user.displayName ?? 'Account',
                              icon: Icons.badge_outlined,
                              subtitle: profile.email,
                              trailing: StatusChip(
                                status: profile.readyToOrder
                                    ? 'Ready to order'
                                    : 'Incomplete',
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ProgressMeter(
                                    label: 'Profile completion',
                                    percent: profile.completionPercent,
                                    caption:
                                        profile.missingEssentialFields.isEmpty
                                        ? 'All essential fields are complete.'
                                        : 'Missing: ${profile.missingEssentialFields.map(Fmt.humanize).join(', ')}',
                                  ),
                                  const SizedBox(height: 12),
                                  DetailRows(
                                    rows: [
                                      (
                                        'Email verified',
                                        profile.emailVerified ? 'Yes' : 'No',
                                      ),
                                      (
                                        'Phone verified',
                                        profile.phoneVerified ? 'Yes' : 'No',
                                      ),
                                      (
                                        'Verification level',
                                        Fmt.humanize(profile.verificationLevel),
                                      ),
                                      ('Workspace', session?.workspace.name),
                                      ('Role', session?.roleName),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SectionCard(
                              title: 'Business details',
                              icon: Icons.business_outlined,
                              subtitle:
                                  'Used on orders, agreements and invoices',
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final twoColumns =
                                      constraints.maxWidth >= 720;
                                  final fields = [
                                    _field('full_name', 'Full name'),
                                    _field('business_name', 'Business name'),
                                    _field('job_title', 'Job title'),
                                    _field(
                                      'phone',
                                      'Phone',
                                      keyboard: TextInputType.phone,
                                      validator: (v) =>
                                          ProfileRules.phoneError(v ?? ''),
                                    ),
                                    _field(
                                      'website',
                                      'Website',
                                      keyboard: TextInputType.url,
                                      validator: (v) =>
                                          ProfileRules.websiteError(v ?? ''),
                                    ),
                                    _field('city', 'City'),
                                    _field('country', 'Country'),
                                    _field(
                                      'business_address',
                                      'Business address',
                                    ),
                                    _field(
                                      'billing_address',
                                      'Billing address',
                                    ),
                                  ];
                                  if (!twoColumns) {
                                    return Column(
                                      children: [
                                        for (final field in fields) ...[
                                          field,
                                          const SizedBox(height: 14),
                                        ],
                                      ],
                                    );
                                  }
                                  return Wrap(
                                    spacing: 14,
                                    runSpacing: 14,
                                    children: [
                                      for (final field in fields)
                                        SizedBox(
                                          width:
                                              (constraints.maxWidth - 14) / 2,
                                          child: field,
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                            const AccountPrivacySection(),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              key: const Key('profile-save'),
                              onPressed: _busy ? null : _save,
                              icon: const Icon(Icons.save_outlined),
                              label: Text(_busy ? 'Saving…' : 'Save profile'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: PageBody(child: SkeletonList(rows: 4, shrinkWrap: true)),
            ),
            error: (error, _) => ErrorState(
              failure: error is Failure
                  ? error
                  : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(profileProvider),
            ),
          ),
        ),
      ],
    );
  }

  Widget _field(
    String key,
    String label, {
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) {
    final (icon, autofill) = switch (key) {
      'full_name' => (Icons.person_outline, AutofillHints.name),
      'business_name' => (
        Icons.business_outlined,
        AutofillHints.organizationName,
      ),
      'job_title' => (Icons.work_outline, AutofillHints.jobTitle),
      'phone' => (Icons.phone_outlined, AutofillHints.telephoneNumber),
      'website' => (Icons.language_outlined, AutofillHints.url),
      'city' => (Icons.location_city_outlined, AutofillHints.addressCity),
      'country' => (Icons.public_outlined, AutofillHints.countryName),
      _ => (Icons.home_outlined, AutofillHints.streetAddressLine1),
    };
    return TextFormField(
      controller: _controllers[key],
      keyboardType: keyboard,
      autofillHints: [autofill],
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      validator: validator,
    );
  }
}
