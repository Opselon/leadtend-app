// Accessible date picker entry modes by screen width: at
// 360dp the calendar day cells must meet the 48dp tap-target
// minimum; below 360dp seven 48dp columns cannot fit, so the
// picker must open in text-input entry mode instead of
// presenting undersized day targets. Dependencies: the
// design-system date picker wrapper only; no network.
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

Widget _app() {
  return MaterialApp(
    theme: withGoldenFont(LtTheme.light()),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: FilledButton(
            onPressed: () => showAccessibleDatePicker(
              context: context,
              initialDate: DateTime(2027, 1, 15),
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
            ),
            child: const Text('Pick date'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('360dp calendar day cells meet tap-target guideline', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.tap(find.text('Pick date'));
    await tester.pumpAndSettle();
    expect(find.text('15'), findsWidgets);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('320dp opens in text-input entry mode', (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.tap(find.text('Pick date'));
    await tester.pumpAndSettle();
    // Input entry mode shows a date text field, not the
    // calendar grid with undersized day cells.
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
