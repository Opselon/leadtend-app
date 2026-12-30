import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_onboarding/domain/entities/onboarding.dart';
import 'package:leadtend_app/features/customer_onboarding/presentation/controllers/customer_onboarding_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Customer onboarding (wave 63): verify email, add phone, claim
/// the business, capture needs, see matching offers. Renders and
/// fetches only with `customer.onboarding.view` (the route guard
/// also redirects); every mutation control needs
/// `customer.onboarding.manage`. All state shown is the server's,
/// refreshed after each confirmed change; email/phone are
/// live-only PII, never cached or logged. SMS states are honest:
/// when the provider is not configured the server's own message
/// is shown and no code entry is offered.
class CustomerOnboardingPage extends ConsumerStatefulWidget {
  const CustomerOnboardingPage({super.key});

  @override
  ConsumerState<CustomerOnboardingPage> createState() =>
      _CustomerOnboardingPageState();
}

class _CustomerOnboardingPageState
    extends ConsumerState<CustomerOnboardingPage> {
  /// Name of the mutation in flight; disables every mutation
  /// control so nothing can double-submit.
  String? _busyAction;

  final _emailCode = TextEditingController();
  bool _emailCodeRequested = false;
  String? _emailMessage;

  final _phone = TextEditingController();
  bool _phoneInitialized = false;
  final _phoneCode = TextEditingController();
  bool _phoneCodeRequested = false;
  String? _phoneMessage;

  final _lookupPhone = TextEditingController();
  final _lookupWebsite = TextEditingController();
  final _lookupName = TextEditingController();
  final _lookupCity = TextEditingController();
  BusinessLookupInput? _lookupInput;
  BusinessLookupResult? _lookupResult;

  final _manualName = TextEditingController();
  final _manualPhone = TextEditingController();
  final _manualWebsite = TextEditingController();
  final _manualCity = TextEditingController();
  final _manualCountry = TextEditingController();
  final _manualCategory = TextEditingController();

  bool get _busy => _busyAction != null;

  @override
  void dispose() {
    _emailCode.dispose();
    _phone.dispose();
    _phoneCode.dispose();
    _lookupPhone.dispose();
    _lookupWebsite.dispose();
    _lookupName.dispose();
    _lookupCity.dispose();
    _manualName.dispose();
    _manualPhone.dispose();
    _manualWebsite.dispose();
    _manualCity.dispose();
    _manualCountry.dispose();
    _manualCategory.dispose();
    super.dispose();
  }

  Future<void> _run(String action, Future<void> Function() body) async {
    if (_busy) return;
    setState(() => _busyAction = action);
    try {
      await body();
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  void _fail(Failure failure) {
    if (mounted) showSnack(context, failure.message);
  }

  Future<void> _refresh() =>
      ref.read(customerOnboardingProvider.notifier).refresh();

  // --- Email -------------------------------------------------

  Future<void> _requestEmailOtp() => _run('email-request', () async {
    final result = await ref
        .read(customerOnboardingRepositoryProvider)
        .requestEmailOtp();
    if (!mounted) return;
    final value = result.valueOrNull;
    if (value == null) {
      _fail(result.failureOrNull!);
      return;
    }
    if (value.alreadyVerified) {
      setState(() {
        _emailCodeRequested = false;
        _emailMessage = 'Your email is already verified.';
      });
      await _refresh();
      return;
    }
    final minutes = (value.expiresInSeconds ?? 600) ~/ 60;
    setState(() {
      _emailCodeRequested = true;
      _emailMessage =
          'We emailed you a 6-digit code. It expires in '
          '$minutes minutes.';
    });
  });

  Future<void> _verifyEmailOtp() => _run('email-verify', () async {
    final result = await ref
        .read(customerOnboardingRepositoryProvider)
        .verifyEmailOtp(_emailCode.text);
    if (!mounted) return;
    if (result.valueOrNull == null) {
      _fail(result.failureOrNull!);
      return;
    }
    _emailCode.clear();
    setState(() {
      _emailCodeRequested = false;
      _emailMessage = null;
    });
    showSnack(context, 'Email verified.');
    await _refresh();
  });

  // --- Phone -------------------------------------------------

  Future<void> _savePhone() => _run('phone-save', () async {
    final result = await ref
        .read(customerOnboardingRepositoryProvider)
        .setPhone(_phone.text);
    if (!mounted) return;
    final value = result.valueOrNull;
    if (value == null) {
      _fail(result.failureOrNull!);
      return;
    }
    _phone.text = value.phone;
    setState(() {
      _phoneCodeRequested = false;
      _phoneMessage = value.smsProviderConfigured
          ? null
          : 'SMS verification is not available yet, so this '
                'number is stored but not verified.';
    });
    showSnack(context, 'Phone number saved.');
    await _refresh();
  });

  Future<void> _requestPhoneOtp() => _run('phone-request', () async {
    final result = await ref
        .read(customerOnboardingRepositoryProvider)
        .requestPhoneOtp();
    if (!mounted) return;
    final value = result.valueOrNull;
    if (value == null) {
      _fail(result.failureOrNull!);
      return;
    }
    setState(() {
      _phoneCodeRequested = value.requested;
      _phoneMessage =
          value.message ??
          (value.smsUnavailable
              ? 'SMS verification is not available yet, so your '
                    'number is stored but not verified.'
              : 'We sent you a 6-digit code by SMS.');
    });
  });

  Future<void> _verifyPhoneOtp() => _run('phone-verify', () async {
    final result = await ref
        .read(customerOnboardingRepositoryProvider)
        .verifyPhoneOtp(_phoneCode.text);
    if (!mounted) return;
    if (result.valueOrNull == null) {
      _fail(result.failureOrNull!);
      return;
    }
    _phoneCode.clear();
    setState(() {
      _phoneCodeRequested = false;
      _phoneMessage = null;
    });
    showSnack(context, 'Phone verified.');
    await _refresh();
  });

  // --- Business ----------------------------------------------

  BusinessLookupInput get _currentLookupInput => BusinessLookupInput(
    phone: _lookupPhone.text,
    website: _lookupWebsite.text,
    businessName: _lookupName.text,
    city: _lookupCity.text,
  );

  Future<void> _lookup() => _run('business-lookup', () async {
    final input = _currentLookupInput;
    final result = await ref
        .read(customerOnboardingRepositoryProvider)
        .lookupBusiness(input);
    if (!mounted) return;
    final value = result.valueOrNull;
    if (value == null) {
      _fail(result.failureOrNull!);
      return;
    }
    setState(() {
      // Remember the exact fields used: claiming a candidate
      // must resend them so the server can re-match.
      _lookupInput = input;
      _lookupResult = value;
    });
  });

  Future<void> _claimCandidate(BusinessCandidate candidate) =>
      _run('business-claim-${candidate.id}', () async {
        final lookup = _lookupInput ?? _currentLookupInput;
        final result = await ref
            .read(customerOnboardingRepositoryProvider)
            .claimBusiness(
              ClaimBusinessInput(
                leadId: candidate.id,
                businessName: lookup.businessName,
                phone: lookup.phone,
                website: lookup.website,
                city: lookup.city,
              ),
            );
        if (!mounted) return;
        await _afterClaim(result);
      });

  Future<void> _claimManual() => _run('business-claim-manual', () async {
    final result = await ref
        .read(customerOnboardingRepositoryProvider)
        .claimBusiness(
          ClaimBusinessInput(
            businessName: _manualName.text,
            phone: _manualPhone.text,
            website: _manualWebsite.text,
            city: _manualCity.text,
            country: _manualCountry.text,
            category: _manualCategory.text,
          ),
        );
    if (!mounted) return;
    await _afterClaim(result);
  });

  Future<void> _afterClaim(Result<ClaimResult> result) async {
    final value = result.valueOrNull;
    if (value == null) {
      _fail(result.failureOrNull!);
      return;
    }
    setState(() => _lookupResult = null);
    showSnack(
      context,
      value.message ?? 'Claim submitted. Ownership is pending verification.',
    );
    await _refresh();
  }

  // --- Needs -------------------------------------------------

  Future<void> _saveNeeds(
    OnboardingState state,
    List<String> goals,
    List<String> needs,
    String? timeframe,
  ) => _run('needs-save', () async {
    final result = await ref
        .read(customerOnboardingRepositoryProvider)
        .saveNeeds(
          NeedsInput(
            goals: goals,
            needs: needs,
            timeframe: timeframe,
            // Echo the stored origin so saving never clobbers a
            // support-invite fast track.
            source: state.source,
            inviteReference: state.inviteReference,
          ),
        );
    if (!mounted) return;
    final value = result.valueOrNull;
    if (value == null) {
      _fail(result.failureOrNull!);
      return;
    }
    // The save returns the full state: apply it directly.
    ref.read(customerOnboardingProvider.notifier).applyServerState(value);
    showSnack(context, 'Your needs are saved.');
  });

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.customerOnboardingView)) {
      // No view permission: render nothing, fetch nothing. The
      // route guard redirects deep links to the forbidden page.
      return const SizedBox.shrink();
    }
    final canManage = caps.has(Perm.customerOnboardingManage);
    final asyncState = ref.watch(customerOnboardingProvider);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const PageHeader(
            eyebrow: 'My Business',
            title: 'Get set up',
            subtitle:
                'Verify your details, claim your business and '
                'tell us what you need',
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: asyncState.when(
                loading: () => const SkeletonList(rows: 4, shrinkWrap: true),
                error: (error, _) => ErrorState(
                  failure: error is Failure
                      ? error
                      : const UnknownFailure(
                          'Could not load your setup. Please try again.',
                        ),
                  onRetry: () => ref.invalidate(customerOnboardingProvider),
                ),
                data: (state) => _body(context, state, canManage),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, OnboardingState state, bool canManage) {
    if (!_phoneInitialized) {
      _phoneInitialized = true;
      _phone.text = state.phone ?? '';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProgressSection(state: state),
        const SizedBox(height: 16),
        _emailSection(context, state, canManage),
        const SizedBox(height: 16),
        _phoneSection(context, state, canManage),
        const SizedBox(height: 16),
        _businessSection(context, state, canManage),
        const SizedBox(height: 16),
        _NeedsSection(
          // Re-seed the form whenever the server's stored values
          // change (e.g. after a save or a refresh).
          key: ValueKey(
            'needs-${state.needs.join(',')}|${state.goals.join('|')}'
            '|${state.timeframe}',
          ),
          state: state,
          canManage: canManage,
          busy: _busy,
          onSave: (goals, needs, timeframe) =>
              _saveNeeds(state, goals, needs, timeframe),
        ),
        const SizedBox(height: 16),
        _OffersSection(state: state),
      ],
    );
  }

  Widget _emailSection(
    BuildContext context,
    OnboardingState state,
    bool canManage,
  ) {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Email',
      icon: Icons.mail_outline,
      subtitle: 'We use it for sign-in and important updates',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.email != null)
            Text(state.email!, style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          if (state.emailVerified)
            const _DoneRow(label: 'Email verified')
          else ...[
            Text(
              'Not verified yet.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (_emailMessage != null) ...[
              const SizedBox(height: 8),
              Text(_emailMessage!),
            ],
            if (canManage) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  key: const Key('onboarding-email-request'),
                  onPressed: _busy ? null : _requestEmailOtp,
                  icon: const Icon(Icons.mark_email_read_outlined),
                  label: Text(
                    _emailCodeRequested ? 'Resend code' : 'Email me a code',
                  ),
                ),
              ),
              if (_emailCodeRequested) ...[
                const SizedBox(height: 12),
                _OtpCodeField(
                  fieldKey: const Key('onboarding-email-code'),
                  controller: _emailCode,
                  label: '6-digit code from your email',
                  onChanged: () => setState(() {}),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    key: const Key('onboarding-email-verify'),
                    onPressed:
                        _busy ||
                            _emailCode.text.length != OnboardingRules.otpLength
                        ? null
                        : _verifyEmailOtp,
                    child: const Text('Verify email'),
                  ),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }

  Widget _phoneSection(
    BuildContext context,
    OnboardingState state,
    bool canManage,
  ) {
    final theme = Theme.of(context);
    final hasPhone = (state.phone ?? '').isNotEmpty;
    return SectionCard(
      title: 'Phone',
      icon: Icons.phone_outlined,
      subtitle: 'Helps us match and verify your business',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            hasPhone ? state.phone! : 'No phone number yet.',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          if (state.phoneVerified)
            const _DoneRow(label: 'Phone verified')
          else
            Text(
              state.smsProviderConfigured
                  ? 'Not verified yet. We can text you a code.'
                  : 'SMS verification is not available yet, so '
                        'this number is stored but not verified.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (_phoneMessage != null) ...[
            const SizedBox(height: 8),
            Text(_phoneMessage!),
          ],
          if (canManage) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('onboarding-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Phone number (international)',
                hintText: 'e.g. +1 555 123 4567',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton(
                  key: const Key('onboarding-phone-save'),
                  onPressed: _busy || _phone.text.trim().isEmpty
                      ? null
                      : _savePhone,
                  child: const Text('Save phone'),
                ),
                if (hasPhone && !state.phoneVerified)
                  OutlinedButton.icon(
                    key: const Key('onboarding-phone-request'),
                    onPressed: _busy ? null : _requestPhoneOtp,
                    icon: const Icon(Icons.sms_outlined),
                    label: const Text('Text me a code'),
                  ),
              ],
            ),
            // Code entry only once a provider is configured and a
            // code was actually requested; never fake an SMS flow.
            if (state.smsProviderConfigured && _phoneCodeRequested) ...[
              const SizedBox(height: 12),
              _OtpCodeField(
                fieldKey: const Key('onboarding-phone-code'),
                controller: _phoneCode,
                label: '6-digit code from the SMS',
                onChanged: () => setState(() {}),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  key: const Key('onboarding-phone-verify'),
                  onPressed:
                      _busy ||
                          _phoneCode.text.length != OnboardingRules.otpLength
                      ? null
                      : _verifyPhoneOtp,
                  child: const Text('Verify phone'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _businessSection(
    BuildContext context,
    OnboardingState state,
    bool canManage,
  ) {
    final theme = Theme.of(context);
    final claim = state.claim;
    final lookup = _lookupResult;
    return SectionCard(
      title: 'Your business',
      icon: Icons.storefront_outlined,
      subtitle: 'Find and claim your business listing',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (claim != null) ...[
            Row(
              children: [
                StatusChip(status: claim.status),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    claim.isVerified
                        ? 'Ownership verified.'
                        : claim.isPending
                        ? 'Ownership is pending verification. '
                              'Complete business verification to '
                              'prove it is yours.'
                        : 'Claim status: ${Fmt.humanize(claim.status)}.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ] else
            Text(
              'No business claimed yet.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (canManage) ...[
            const SizedBox(height: 12),
            Text(
              'Search by phone, website, or business name + city.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('onboarding-lookup-phone'),
              controller: _lookupPhone,
              keyboardType: TextInputType.phone,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Business phone'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('onboarding-lookup-website'),
              controller: _lookupWebsite,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Website',
                hintText: 'e.g. example.com',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('onboarding-lookup-name'),
              controller: _lookupName,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Business name'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('onboarding-lookup-city'),
              controller: _lookupCity,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'City'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const Key('onboarding-lookup-search'),
                onPressed: _busy || !_currentLookupInput.isSearchable
                    ? null
                    : _lookup,
                icon: const Icon(Icons.search),
                label: const Text('Search'),
              ),
            ),
            if (lookup != null) ...[
              const SizedBox(height: 16),
              if (!lookup.found || lookup.candidates.isEmpty)
                const Text(
                  'No matching business found. Check the details, '
                  'or add your business manually below.',
                )
              else ...[
                Text(
                  lookup.question ?? 'Is this your business?',
                  style: theme.textTheme.titleSmall,
                ),
                for (final candidate in lookup.candidates) ...[
                  const SizedBox(height: 12),
                  _CandidateCard(
                    candidate: candidate,
                    busy: _busy,
                    onClaim: () => _claimCandidate(candidate),
                  ),
                ],
              ],
            ],
            const SizedBox(height: 20),
            Text(
              'Not listed? Add your business manually.',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('onboarding-manual-name'),
              controller: _manualName,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Business name (required)',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('onboarding-manual-phone'),
              controller: _manualPhone,
              keyboardType: TextInputType.phone,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('onboarding-manual-website'),
              controller: _manualWebsite,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Website'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('onboarding-manual-city'),
              controller: _manualCity,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'City'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('onboarding-manual-country'),
              controller: _manualCountry,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Country code',
                hintText: 'e.g. US',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('onboarding-manual-category'),
              controller: _manualCategory,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                key: const Key('onboarding-manual-claim'),
                onPressed: _busy || _manualName.text.trim().isEmpty
                    ? null
                    : _claimManual,
                child: const Text('Claim this business'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DoneRow extends StatelessWidget {
  const _DoneRow({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(Icons.check_circle, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(label, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

class _OtpCodeField extends StatelessWidget {
  const _OtpCodeField({
    required this.fieldKey,
    required this.controller,
    required this.label,
    required this.onChanged,
  });
  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: fieldKey,
      controller: controller,
      keyboardType: TextInputType.number,
      autocorrect: false,
      maxLength: OnboardingRules.otpLength,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label, counterText: ''),
      onChanged: (_) => onChanged(),
    );
  }
}

class _CandidateCard extends StatelessWidget {
  const _CandidateCard({
    required this.candidate,
    required this.busy,
    required this.onClaim,
  });
  final BusinessCandidate candidate;
  final bool busy;
  final VoidCallback onClaim;

  String get _matchLabel => switch (candidate.matchMethod) {
    'phone' => 'Matched by phone',
    'website' => 'Matched by website',
    'name_city' => 'Matched by name and city',
    _ => 'Possible match',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = <String>[
      if ((candidate.category ?? '').isNotEmpty) candidate.category!,
      if ((candidate.industryGroup ?? '').isNotEmpty) candidate.industryGroup!,
      if ((candidate.city ?? '').isNotEmpty)
        [
          candidate.city,
          candidate.countryCode,
        ].where((part) => (part ?? '').isNotEmpty).join(', '),
      if (candidate.rating != null)
        'Rating ${candidate.rating!.toStringAsFixed(1)}'
            '${candidate.reviewCount != null ? ' from ${candidate.reviewCount} reviews' : ''}',
    ];
    return PremiumCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(candidate.businessName, style: theme.textTheme.titleSmall),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              meta.join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if ((candidate.websiteUrl ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(candidate.websiteUrl!, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: LtTag(label: _matchLabel),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              key: Key('onboarding-claim-${candidate.id}'),
              onPressed: busy ? null : onClaim,
              child: const Text('Yes, claim this business'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressSection extends StatelessWidget {
  const _ProgressSection({required this.state});
  final OnboardingState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final engine = state.engine;
    final percent = engine.progressPercent.clamp(0, 100);
    final estimate = engine.timeframeEstimate;
    return SectionCard(
      title: 'Your setup progress',
      icon: Icons.flag_outlined,
      subtitle: 'Based on what is actually done, nothing guessed',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('$percent%', style: theme.textTheme.headlineSmall),
              const SizedBox(width: 12),
              Flexible(child: StatusChip(status: engine.status)),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: 'Setup $percent percent complete',
            child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          if (state.fastTrack) ...[
            const SizedBox(height: 12),
            const Text(
              'Fast track: our support team invited you, so we '
              'will help you finish setup first.',
            ),
          ],
          const SizedBox(height: 16),
          for (final step in engine.steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(
                    step.done
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 20,
                    color: step.done
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      step.label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: step.done
                            ? null
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    step.done ? 'Done' : 'To do',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          if (estimate?.estimatedDays != null &&
              estimate!.estimatedDays! > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Estimated time to finish setup: about '
              '${estimate.estimatedDays} '
              '${estimate.estimatedDays == 1 ? 'day' : 'days'} '
              '(estimate only, not a promise).',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NeedsSection extends StatefulWidget {
  const _NeedsSection({
    super.key,
    required this.state,
    required this.canManage,
    required this.busy,
    required this.onSave,
  });
  final OnboardingState state;
  final bool canManage;
  final bool busy;
  final Future<void> Function(
    List<String> goals,
    List<String> needs,
    String? timeframe,
  )
  onSave;

  @override
  State<_NeedsSection> createState() => _NeedsSectionState();
}

class _NeedsSectionState extends State<_NeedsSection> {
  late final Set<String> _selected = {...widget.state.needs};
  late final List<String> _goals = [...widget.state.goals];
  late String? _timeframe = widget.state.timeframe;
  final _goal = TextEditingController();

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  void _addGoal() {
    final goal = _goal.text.trim();
    if (goal.isEmpty || _goals.length >= OnboardingRules.maxGoals) return;
    if (_goals.contains(goal)) {
      _goal.clear();
      setState(() {});
      return;
    }
    setState(() {
      _goals.add(goal);
      _goal.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final editable = widget.canManage && !widget.busy;
    return SectionCard(
      title: 'What do you need?',
      icon: Icons.checklist_outlined,
      subtitle: 'Pick what would help your business most',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final need in onboardingNeedCatalog)
                FilterChip(
                  key: Key('onboarding-need-${need.key}'),
                  label: Text(need.label),
                  selected: _selected.contains(need.key),
                  onSelected: editable
                      ? (selected) => setState(() {
                          if (selected) {
                            _selected.add(need.key);
                          } else {
                            _selected.remove(need.key);
                          }
                        })
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Your goals', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          if (_goals.isEmpty)
            Text(
              'No goals yet. Add up to ${OnboardingRules.maxGoals}, '
              'for example "More bookings from Google".',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final goal in _goals)
                  Chip(
                    label: Text(goal),
                    onDeleted: editable
                        ? () => setState(() => _goals.remove(goal))
                        : null,
                  ),
              ],
            ),
          if (widget.canManage) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('onboarding-goal'),
                    controller: _goal,
                    maxLength: OnboardingRules.maxGoalLength,
                    decoration: const InputDecoration(
                      labelText: 'Add a goal',
                      counterText: '',
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _addGoal(),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  key: const Key('onboarding-goal-add'),
                  onPressed:
                      editable &&
                          _goal.text.trim().isNotEmpty &&
                          _goals.length < OnboardingRules.maxGoals
                      ? _addGoal
                      : null,
                  child: const Text('Add'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text('Timeframe', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final timeframe in onboardingTimeframes)
                ChoiceChip(
                  key: Key('onboarding-timeframe-${timeframe.key}'),
                  label: Text(timeframe.label),
                  selected: _timeframe == timeframe.key,
                  onSelected: editable
                      ? (_) => setState(() => _timeframe = timeframe.key)
                      : null,
                ),
              ChoiceChip(
                key: const Key('onboarding-timeframe-none'),
                label: const Text('No timeframe'),
                selected: _timeframe == null,
                onSelected: editable
                    ? (_) => setState(() => _timeframe = null)
                    : null,
              ),
            ],
          ),
          if (widget.canManage) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                key: const Key('onboarding-needs-save'),
                onPressed: widget.busy
                    ? null
                    : () => widget.onSave(
                        List.of(_goals),
                        // Catalog order, whatever the tap order was.
                        [
                          for (final need in onboardingNeedCatalog)
                            if (_selected.contains(need.key)) need.key,
                        ],
                        _timeframe,
                      ),
                child: const Text('Save my needs'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OffersSection extends StatelessWidget {
  const _OffersSection({required this.state});
  final OnboardingState state;

  String? _priceLabel(OnboardingOffer offer) => switch (offer.price) {
    null || '' => null,
    'see_pricing_api' => 'See pricing',
    final price => price,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final offers = state.engine.offers;
    return SectionCard(
      title: 'Suggested for you',
      icon: Icons.lightbulb_outline,
      subtitle: 'Matching services for the needs you picked',
      child: offers.isEmpty
          ? Text(
              'Tell us what you need above and we will suggest '
              'matching services here.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < offers.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  PremiumCard(
                    padding: const EdgeInsets.all(16),
                    onTap: offers[i].serviceSlug.isEmpty
                        ? null
                        : () => context.push(
                            '/services/${offers[i].serviceSlug}',
                          ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                offers[i].title,
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                offers[i].basis == 'selected_need'
                                    ? 'Based on your '
                                          '${onboardingNeedLabel(offers[i].need)} '
                                          'need'
                                    : onboardingNeedLabel(offers[i].need),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              if (_priceLabel(offers[i]) != null) ...[
                                const SizedBox(height: 6),
                                LtTag(label: _priceLabel(offers[i])!),
                              ],
                            ],
                          ),
                        ),
                        if (offers[i].serviceSlug.isNotEmpty)
                          Icon(
                            Icons.chevron_right,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
