import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/workspace_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Business registration + strong profile: view/edit the customer's
/// own business, social links and locations, with the server
/// completion percentage and missing-fields checklist.
class BusinessPage extends ConsumerWidget {
  const BusinessPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(businessProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(businessProvider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const PageHeader(
            title: 'Business profile',
            subtitle: 'Your business, as LeadTend knows it',
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: state.when(
                loading: () => const SkeletonList(rows: 4, shrinkWrap: true),
                error: (error, _) => WorkspaceUnavailable(
                  section: 'Business profile',
                  failure: asFailure(error, 'Could not load your business.'),
                  onRetry: () => ref.invalidate(businessProvider),
                ),
                data: (data) => _BusinessBody(state: data),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BusinessBody extends ConsumerWidget {
  const _BusinessBody({required this.state});
  final BusinessState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final business = state.business;
    final caps = ref.watch(capabilitiesProvider);
    // Write action: shown to customers; when the backend has granted
    // permissions, the update key decides. (Pre-deploy the endpoint
    // answers honestly and the form reports it.)
    final canEdit =
        caps.has(Perm.customerBusinessUpdate) ||
        caps.permissions.isEmpty ||
        caps.isCustomer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: business?.businessName ?? 'Register your business',
          subtitle: business == null
              ? 'Add your business so LeadTend can tailor services, '
                    'KPIs and support to it.'
              : business.industry,
          trailing: canEdit
              ? FilledButton.icon(
                  onPressed: () => _openEditor(context, ref, business),
                  icon: Icon(
                    business == null
                        ? Icons.add_business_outlined
                        : Icons.edit_outlined,
                  ),
                  label: Text(business == null ? 'Register' : 'Edit'),
                )
              : null,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CompletionRing(percent: state.completionPercent),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.completionPercent == null
                          ? 'Completion is computed by LeadTend once '
                                'your business is registered.'
                          : 'Your business profile is '
                                '${state.completionPercent}% complete.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (state.missingFields.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text('Still missing', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 6),
                      for (final field in state.missingFields)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Icon(
                                Icons.radio_button_unchecked,
                                size: 18,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(Fmt.humanize(field))),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (business != null) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Details',
            child: DetailRows(
              rows: [
                ('Industry', business.industry),
                ('Website', business.website),
                ('Description', business.description),
                ('Country', business.country),
                ('City', business.city),
                ('Address', business.address),
                ('Phone', business.phone),
                ('Email', business.email),
                ('Goals', business.goals),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Social media',
            subtitle: 'Your business profiles',
            child: _SocialLinks(business: business),
          ),
          if (business.locations.isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionCard(
              title: 'Locations',
              child: Column(
                children: [
                  for (final location in business.locations)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.place_outlined),
                      title: Text(location.name ?? location.city ?? 'Location'),
                      subtitle: Text(
                        [
                          location.city,
                          location.address,
                          location.phone,
                        ].whereType<String>().join(' · '),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref,
    BusinessProfile? business,
  ) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => BusinessEditorPage(initial: business)),
    );
    if (saved == true) {
      ref.invalidate(businessProvider);
      ref.invalidate(customerKpisProvider);
    }
  }
}

class _SocialLinks extends StatelessWidget {
  const _SocialLinks({required this.business});
  final BusinessProfile business;

  @override
  Widget build(BuildContext context) {
    final present = [
      for (final platform in businessSocialPlatforms)
        if ((business.socialLinks[platform] ?? '').isNotEmpty) platform,
    ];
    if (present.isEmpty) {
      return const Text(
        'No social profiles linked yet. Add them with Edit so '
        'customers can find you.',
      );
    }
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final platform in present)
          ActionChip(
            avatar: Icon(socialIcon(platform), size: 18),
            label: Text(socialLabel(platform)),
            onPressed: () => openBusinessLink(business.socialLinks[platform]!),
          ),
      ],
    );
  }
}

/// Add/edit form for the business profile, social links and locations.
class BusinessEditorPage extends ConsumerStatefulWidget {
  const BusinessEditorPage({super.key, this.initial});
  final BusinessProfile? initial;

  @override
  ConsumerState<BusinessEditorPage> createState() => _BusinessEditorPageState();
}

class _LocationControllers {
  _LocationControllers(BusinessLocation? location)
    : name = TextEditingController(text: location?.name ?? ''),
      city = TextEditingController(text: location?.city ?? ''),
      address = TextEditingController(text: location?.address ?? ''),
      phone = TextEditingController(text: location?.phone ?? '');
  final TextEditingController name;
  final TextEditingController city;
  final TextEditingController address;
  final TextEditingController phone;

  BusinessLocation get value => BusinessLocation(
    name: _text(name),
    city: _text(city),
    address: _text(address),
    phone: _text(phone),
  );

  void dispose() {
    name.dispose();
    city.dispose();
    address.dispose();
    phone.dispose();
  }
}

String? _text(TextEditingController controller) {
  final value = controller.text.trim();
  return value.isEmpty ? null : value;
}

class _BusinessEditorPageState extends ConsumerState<BusinessEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields;
  late final Map<String, TextEditingController> _social;
  late final List<_LocationControllers> _locations;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final b = widget.initial;
    TextEditingController c(String? value) =>
        TextEditingController(text: value ?? '');
    _fields = {
      'business_name': c(b?.businessName),
      'industry': c(b?.industry),
      'website': c(b?.website),
      'description': c(b?.description),
      'logo_url': c(b?.logoUrl),
      'country': c(b?.country),
      'city': c(b?.city),
      'address': c(b?.address),
      'phone': c(b?.phone),
      'email': c(b?.email),
      'goals': c(b?.goals),
    };
    _social = {
      for (final platform in businessSocialPlatforms)
        platform: c(b?.socialLinks[platform]),
    };
    _locations = [
      for (final location in b?.locations ?? const <BusinessLocation>[])
        _LocationControllers(location),
    ];
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    for (final controller in _social.values) {
      controller.dispose();
    }
    for (final location in _locations) {
      location.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final profile = BusinessProfile(
      businessName: _text(_fields['business_name']!),
      industry: _text(_fields['industry']!),
      website: _text(_fields['website']!),
      description: _text(_fields['description']!),
      logoUrl: _text(_fields['logo_url']!),
      country: _text(_fields['country']!),
      city: _text(_fields['city']!),
      address: _text(_fields['address']!),
      phone: _text(_fields['phone']!),
      email: _text(_fields['email']!),
      goals: _text(_fields['goals']!),
      socialLinks: {
        for (final platform in businessSocialPlatforms)
          platform: _text(_social[platform]!),
      },
      locations: [for (final location in _locations) location.value],
    );
    final result = await ref
        .read(customerWorkspaceRepositoryProvider)
        .updateBusiness(profile);
    if (!mounted) return;
    result.fold(
      (_) {
        showSnack(context, 'Business profile saved');
        Navigator.of(context).pop(true);
      },
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null ? 'Register business' : 'Edit business',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            PageBody(
              maxWidth: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    NoticeBanner(message: _error!, isError: true),
                    const SizedBox(height: 16),
                  ],
                  WorkspaceField(
                    controller: _fields['business_name']!,
                    label: 'Business name *',
                    prefixIcon: Icons.business_outlined,
                    validator: (v) => requiredField(v, 'Business name'),
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: _fields['industry']!,
                    label: 'Industry',
                    hint: 'e.g. Dental clinic, plumbing, e-commerce',
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: _fields['website']!,
                    label: 'Website',
                    hint: 'https://example.com',
                    keyboardType: TextInputType.url,
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: _fields['description']!,
                    label: 'Description',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: _fields['logo_url']!,
                    label: 'Logo URL',
                    keyboardType: TextInputType.url,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: WorkspaceField(
                          controller: _fields['country']!,
                          label: 'Country',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: WorkspaceField(
                          controller: _fields['city']!,
                          label: 'City',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: _fields['address']!,
                    label: 'Address',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: WorkspaceField(
                          controller: _fields['phone']!,
                          label: 'Phone',
                          keyboardType: TextInputType.phone,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: WorkspaceField(
                          controller: _fields['email']!,
                          label: 'Email',
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            final text = v?.trim() ?? '';
                            if (text.isEmpty) return null;
                            return text.contains('@')
                                ? null
                                : 'Enter a valid email';
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: _fields['goals']!,
                    label: 'Goals',
                    hint: 'What should LeadTend help you achieve?',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Social media',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  for (final platform in businessSocialPlatforms) ...[
                    WorkspaceField(
                      controller: _social[platform]!,
                      label: socialLabel(platform),
                      hint: 'Profile URL or handle',
                      prefixIcon: socialIcon(platform),
                      keyboardType: TextInputType.url,
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Locations',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(
                          () => _locations.add(_LocationControllers(null)),
                        ),
                        icon: const Icon(Icons.add_location_alt_outlined),
                        label: const Text('Add location'),
                      ),
                    ],
                  ),
                  for (var i = 0; i < _locations.length; i++) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Location ${i + 1}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove location ${i + 1}',
                                  onPressed: () => setState(() {
                                    _locations.removeAt(i).dispose();
                                  }),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            WorkspaceField(
                              controller: _locations[i].name,
                              label: 'Name',
                            ),
                            const SizedBox(height: 12),
                            WorkspaceField(
                              controller: _locations[i].city,
                              label: 'City',
                            ),
                            const SizedBox(height: 12),
                            WorkspaceField(
                              controller: _locations[i].address,
                              label: 'Address',
                            ),
                            const SizedBox(height: 12),
                            WorkspaceField(
                              controller: _locations[i].phone,
                              label: 'Phone',
                              keyboardType: TextInputType.phone,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Saving…' : 'Save business'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
