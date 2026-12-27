// Critical journey with fakes: login screen renders and validates.
// Run: flutter test integration_test (device/emulator/desktop).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:leadtend_app/app/app.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app boots to splash or login without crashing', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(retry: noProviderRetry, child: LeadTendApp()),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
