// Desktop keyboard-navigation audit: every interactive surface class
// in lib/ (buttons 861, text fields 326, dialogs/sheets/menus 201,
// ListTiles 172, chips/tabs/segmented 145, IconButtons 121, dropdowns
// 20, InkWell cards 13, switches/checkboxes/sliders 8, navigation
// shell/rail/bar — grep denominator over 475 Dart files) must be
// reachable by Tab, activatable by Enter/Space or arrows, dismissible
// by Esc where it is a transient surface, and show a focus indicator
// with at least 3:1 non-text contrast (WCAG 1.4.11 / 2.4.7) in both
// themes. The shell must offer skip-to-content past the sidebar and
// keep Ctrl/Cmd+1..9 destination shortcuts working without stealing
// plain typing from text fields.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:material_ui/material_ui.dart';

double _luminance(Color color) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Future<void> _tab(WidgetTester tester, {bool shift = false}) async {
  if (shift) {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  }
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (shift) {
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  }
  await tester.pump();
}

bool _focusedWithin(WidgetTester tester, Finder finder) {
  final focusContext = FocusManager.instance.primaryFocus?.context;
  if (focusContext == null) return false;
  final targets = finder.evaluate().toSet();
  if (targets.contains(focusContext)) return true;
  // Focus node inside the target widget (e.g. TextField), or the
  // target label inside the focused widget (e.g. button text).
  var inside = false;
  focusContext.visitAncestorElements((element) {
    if (targets.contains(element)) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

Future<void> _tabUntil(
  WidgetTester tester,
  Finder finder, {
  int maxTabs = 40,
}) async {
  for (var i = 0; i < maxTabs; i++) {
    if (_focusedWithin(tester, finder)) return;
    await _tab(tester);
  }
  expect(
    _focusedWithin(tester, finder),
    isTrue,
    reason: 'Tab never reached $finder',
  );
}

/// The interactive widget wrapping a visible label, so focus checks
/// compare against the focusable element, not its text child.
Finder _interactive(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate(
    (w) =>
        w is FilledButton ||
        w is TextButton ||
        w is OutlinedButton ||
        w is ListTile ||
        w is PremiumCard ||
        w is ChoiceChip ||
        w is Tab ||
        w is SegmentedButton<String>,
  ),
);

Widget _app(Widget home, {bool light = false}) => MaterialApp(
  theme: light ? LtTheme.light() : LtTheme.dark(),
  home: Scaffold(body: home),
);

void main() {
  group('visible focus indicator (WCAG 2.4.7, 3:1 non-text)', () {
    for (final (name, theme) in [
      ('dark', LtTheme.dark()),
      ('light', LtTheme.light()),
    ]) {
      test('$name button classes resolve a focused outline >= 3:1', () {
        final styles = <String, ButtonStyle?>{
          'filled': theme.filledButtonTheme.style,
          'text': theme.textButtonTheme.style,
          'outlined': theme.outlinedButtonTheme.style,
          'icon': theme.iconButtonTheme.style,
          'segmented': theme.segmentedButtonTheme.style,
        };
        for (final entry in styles.entries) {
          final side = entry.value?.side?.resolve({WidgetState.focused});
          expect(
            side,
            isNotNull,
            reason: '$name ${entry.key} button has no focused outline',
          );
          expect(
            side!.width,
            greaterThanOrEqualTo(1.6),
            reason: '$name ${entry.key} focused outline too thin',
          );
          for (final background in [
            theme.colorScheme.surface,
            theme.scaffoldBackgroundColor,
            theme.cardTheme.color!,
          ]) {
            expect(
              _contrast(side.color, background),
              greaterThanOrEqualTo(3),
              reason:
                  '$name ${entry.key} focused outline '
                  '${_contrast(side.color, background).toStringAsFixed(2)}:1 '
                  'on $background',
            );
          }
        }
      });

      test('$name focus wash is clearly visible on surfaces', () {
        // InkWell/ListTile/chip/navigation focus paints theme.focusColor
        // over the surface; the blended result must differ from the
        // surface by a clearly perceivable step (the old 0.14 alpha
        // measured only 1.22:1).
        for (final surface in [
          theme.colorScheme.surface,
          theme.scaffoldBackgroundColor,
        ]) {
          final blended = Color.alphaBlend(theme.focusColor, surface);
          expect(
            _contrast(blended, surface),
            greaterThanOrEqualTo(1.45),
            reason:
                '$name focus wash '
                '${_contrast(blended, surface).toStringAsFixed(2)}:1 '
                'on $surface is too faint to see',
          );
        }
      });
    }
  });

  group('Tab traversal and activation per surface class', () {
    testWidgets('buttons, tile, card, chip, icon, field, switch, '
        'checkbox are Tab-reachable and Enter/Space activates', (tester) async {
      final activated = <String>[];
      var switchValue = false;
      var checkboxValue = false;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => ListView(
              children: [
                FilledButton(
                  onPressed: () => activated.add('filled'),
                  child: const Text('Filled action'),
                ),
                TextButton(
                  onPressed: () => activated.add('text'),
                  child: const Text('Text action'),
                ),
                OutlinedButton(
                  onPressed: () => activated.add('outlined'),
                  child: const Text('Outlined action'),
                ),
                IconButton(
                  tooltip: 'Icon action',
                  onPressed: () => activated.add('icon'),
                  icon: const Icon(Icons.add),
                ),
                ListTile(
                  title: const Text('Tile action'),
                  onTap: () => activated.add('tile'),
                ),
                PremiumCard(
                  onTap: () => activated.add('card'),
                  child: const Text('Card action'),
                ),
                ChoiceChip(
                  label: const Text('Chip action'),
                  selected: false,
                  onSelected: (_) => activated.add('chip'),
                ),
                const TextField(
                  decoration: InputDecoration(labelText: 'Name field'),
                ),
                Switch(
                  value: switchValue,
                  onChanged: (v) => setState(() => switchValue = v),
                ),
                Checkbox(
                  value: checkboxValue,
                  onChanged: (v) => setState(() => checkboxValue = v ?? false),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final label in ['Filled action', 'Text action', 'Outlined action']) {
        await _tabUntil(tester, _interactive(label));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
      }
      await _tabUntil(
        tester,
        find.ancestor(
          of: find.byTooltip('Icon action'),
          matching: find.byType(IconButton),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await _tabUntil(tester, _interactive('Tile action'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await _tabUntil(tester, _interactive('Card action'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await _tabUntil(tester, _interactive('Chip action'));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await _tabUntil(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'typed');
      await _tabUntil(tester, find.byType(Switch));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await _tabUntil(tester, find.byType(Checkbox));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(activated, [
        'filled',
        'text',
        'outlined',
        'icon',
        'tile',
        'card',
        'chip',
      ]);
      expect(switchValue, isTrue);
      expect(checkboxValue, isTrue);

      // Shift-Tab walks back to the previous stop.
      await _tab(tester, shift: true);
      expect(_focusedWithin(tester, find.byType(Switch)), isTrue);
    });

    testWidgets('segmented button and slider respond to arrow keys', (
      tester,
    ) async {
      var segment = 'a';
      var slider = 0.5;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'a', label: Text('Alpha')),
                    ButtonSegment(value: 'b', label: Text('Beta')),
                  ],
                  selected: {segment},
                  onSelectionChanged: (s) => setState(() => segment = s.first),
                ),
                Slider(
                  value: slider,
                  onChanged: (v) => setState(() => slider = v),
                ),
              ],
            ),
          ),
        ),
      );
      await _tabUntil(tester, _interactive('Alpha'));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(segment, 'b');

      await _tabUntil(tester, find.byType(Slider));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(slider, greaterThan(0.5));
    });

    testWidgets('tab bar arrows move and Enter selects', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: LtTheme.dark(),
          home: DefaultTabController(
            length: 2,
            child: Scaffold(
              appBar: AppBar(
                bottom: const TabBar(
                  tabs: [
                    Tab(text: 'First tab'),
                    Tab(text: 'Second tab'),
                  ],
                ),
              ),
              body: const TabBarView(
                children: [Text('First body'), Text('Second body')],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tabUntil(tester, find.byType(TabBar));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Second body'), findsOneWidget);
    });

    testWidgets('search field Esc clears text and keeps focus', (tester) async {
      final controller = TextEditingController(text: 'query');
      addTearDown(controller.dispose);
      var lastValue = 'query';
      await tester.pumpWidget(
        _app(
          SearchField(
            controller: controller,
            hint: 'Search',
            onChanged: (v) => lastValue = v,
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(lastValue, isEmpty);
      expect(_focusedWithin(tester, find.byType(TextField)), isTrue);
    });
  });

  group('transient surfaces: Esc, focus trap, restoration', () {
    testWidgets('dialog traps Tab, Esc closes, focus returns to opener', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => FilledButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Confirm thing'),
                  content: const TextField(
                    decoration: InputDecoration(labelText: 'Note'),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Confirm'),
                    ),
                  ],
                ),
              ),
              child: const Text('Open dialog'),
            ),
          ),
        ),
      );
      await _tabUntil(tester, _interactive('Open dialog'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Confirm thing'), findsOneWidget);
      // Tab cycles inside the dialog only.
      for (var i = 0; i < 6; i++) {
        await _tab(tester);
        expect(
          _focusedWithin(tester, find.byType(AlertDialog)),
          isTrue,
          reason: 'focus escaped the dialog on Tab ${i + 1}',
        );
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Confirm thing'), findsNothing);
      expect(_focusedWithin(tester, _interactive('Open dialog')), isTrue);
    });

    testWidgets('bottom sheet Esc closes and restores focus', (tester) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => FilledButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => ListTile(
                  title: const Text('Sheet action'),
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
              child: const Text('Open sheet'),
            ),
          ),
        ),
      );
      await _tabUntil(tester, _interactive('Open sheet'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Sheet action'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Sheet action'), findsNothing);
      expect(_focusedWithin(tester, _interactive('Open sheet')), isTrue);
    });

    testWidgets('popup menu arrows + Enter select, Esc dismisses', (
      tester,
    ) async {
      String? chosen;
      await tester.pumpWidget(
        _app(
          PopupMenuButton<String>(
            tooltip: 'Menu action',
            onSelected: (v) => chosen = v,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'one', child: Text('Menu one')),
              PopupMenuItem(value: 'two', child: Text('Menu two')),
            ],
          ),
        ),
      );
      await _tabUntil(
        tester,
        find.ancestor(
          of: find.byTooltip('Menu action'),
          matching: find.byType(PopupMenuButton<String>),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Menu one'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(chosen, isNotNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Menu one'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Menu one'), findsNothing);
    });

    testWidgets('dropdown opens with Enter and selects with arrows', (
      tester,
    ) async {
      var value = 'a';
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => DropdownButton<String>(
              value: value,
              items: const [
                DropdownMenuItem(value: 'a', child: Text('Choice A')),
                DropdownMenuItem(value: 'b', child: Text('Choice B')),
              ],
              onChanged: (v) => setState(() => value = v ?? value),
            ),
          ),
        ),
      );
      await _tabUntil(tester, find.byType(DropdownButton<String>));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(value, 'b');
    });
  });

  group('desktop shell', () {
    Future<GoRouter> pumpShell(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/explore',
        routes: [
          ShellRoute(
            builder: (context, state, child) => AppShell(child: child),
            routes: [
              GoRoute(
                path: '/explore',
                builder: (_, _) => Scaffold(
                  body: Column(
                    children: [
                      const TextField(
                        decoration: InputDecoration(labelText: 'Search'),
                      ),
                      FilledButton(
                        onPressed: () {},
                        child: const Text('Content action'),
                      ),
                    ],
                  ),
                ),
              ),
              GoRoute(
                path: '/services',
                builder: (_, _) => const Scaffold(body: Text('Services page')),
              ),
              GoRoute(
                path: '/blog',
                builder: (_, _) => const Scaffold(body: Text('Blog page')),
              ),
              GoRoute(
                path: '/updates',
                builder: (_, _) => const Scaffold(body: Text('Updates page')),
              ),
              GoRoute(
                path: '/support',
                builder: (_, _) => const Scaffold(body: Text('Support page')),
              ),
            ],
          ),
          GoRoute(path: '/login', builder: (_, _) => const Scaffold()),
          GoRoute(path: '/register', builder: (_, _) => const Scaffold()),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWithValue(null),
            capabilitiesProvider.overrideWithValue(const Capabilities.none()),
          ],
          child: MaterialApp.router(
            theme: LtTheme.dark(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return router;
    }

    testWidgets('first Tab offers skip-to-content past the sidebar', (
      tester,
    ) async {
      await pumpShell(tester);
      await _tab(tester);
      expect(
        _focusedWithin(tester, _interactive('Skip to content')),
        isTrue,
        reason: 'first Tab stop is not the skip-to-content link',
      );
      final opacity = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.text('Skip to content'),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(opacity.opacity, 1, reason: 'skip link invisible when focused');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      // Focus is now inside the page content, not the sidebar.
      expect(
        _focusedWithin(tester, find.byType(TextField)) ||
            _focusedWithin(tester, _interactive('Content action')),
        isTrue,
        reason: 'skip link did not move focus into the content',
      );
    });

    testWidgets('Ctrl+2 jumps destination; plain digits still type', (
      tester,
    ) async {
      final router = await pumpShell(tester);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.pump();
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        '/explore',
        reason: 'plain digit in a text field must not navigate',
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(router.routerDelegate.currentConfiguration.uri.path, '/services');
    });
  });
}
