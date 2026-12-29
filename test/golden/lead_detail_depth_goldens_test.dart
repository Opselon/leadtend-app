@Tags(['golden'])
library;

// Golden screenshots of the wave 48 lead detail depth sections
// (contact points, media references, provenance) with fixture
// data (tests only).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_detail_depth.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FakeRepo extends Fake implements LeadsRepository {
  @override
  Future<Result<List<LeadContactPoint>>> leadContactPoints(String id) async =>
      const Ok([
        LeadContactPoint(
          JsonRecord({
            'id': 'point-1',
            'channel': 'whatsapp',
            'value_raw': '+1 512 555 0100',
            'is_primary': true,
            'is_verified': true,
            'do_not_contact': false,
            'source': 'manual',
          }),
        ),
        LeadContactPoint(
          JsonRecord({
            'id': 'point-2',
            'channel': 'email',
            'value_raw': 'owner@alphabakery.example',
            'is_primary': false,
            'is_verified': false,
            'do_not_contact': false,
            'source': 'public_website',
          }),
        ),
      ]);

  @override
  Future<Result<List<LeadMediaReference>>> leadMedia(String id) async =>
      const Ok([
        LeadMediaReference(
          JsonRecord({
            'id': 'media-1',
            'media_kind': 'photo',
            'url': 'https://example.com/storefront.jpg',
            'source': 'public_website',
            'caption': 'Storefront',
          }),
        ),
      ]);

  @override
  Future<Result<List<LeadProvenanceEntry>>> leadProvenance(String id) async =>
      const Ok([
        LeadProvenanceEntry({
          'attribute': 'phone',
          'source': 'google_places',
          'verification_state': 'unverified',
          'confidence': 80,
          'method': 'provider_sync',
        }),
        LeadProvenanceEntry({
          'attribute': 'website_url',
          'source': 'public_website',
          'verification_state': 'verified',
          'confidence': 95,
          'method': 'crawl',
        }),
      ]);
}

Widget _harness({required bool light}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [leadsRepositoryProvider.overrideWithValue(_FakeRepo())],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: const Scaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.all(20),
          child: LeadDetailDepthSections(
            leadId: 'lead-1',
            capabilities: Capabilities(
              roleKey: 'staff',
              roleName: 'Staff',
              permissions: [
                GrantedPermission(key: Perm.leadContactView, scope: 'all'),
                GrantedPermission(key: Perm.leadContactUpdate, scope: 'all'),
                GrantedPermission(key: Perm.mediaView, scope: 'all'),
                GrantedPermission(key: Perm.mediaManage, scope: 'all'),
                GrantedPermission(key: Perm.leadProvenanceView, scope: 'all'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(loadGoldenFonts);

  Future<void> shot(
    WidgetTester tester,
    String name, {
    required Size size,
    required bool light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(light: light));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('Contact points'), findsOneWidget);
    expect(find.text('Media references'), findsOneWidget);
    expect(find.text('Data provenance'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('lead detail depth light mobile', (tester) async {
    await shot(
      tester,
      'lead-detail-depth-mobile-light',
      size: const Size(430, 1200),
      light: true,
    );
  });
  testWidgets('lead detail depth dark desktop', (tester) async {
    await shot(
      tester,
      'lead-detail-depth-desktop',
      size: const Size(1280, 1000),
      light: false,
    );
  });
}
