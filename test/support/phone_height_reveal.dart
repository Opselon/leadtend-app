// Shared phone-height reveal for large-text accessibility probes.
//
// Why: probes run at a realistic 800dp viewport height so vertical
// overflow inside dialogs is actually exercised. Openers below the
// fold of a lazy list do not exist until scrolled to, and
// Scrollable.ensureVisible computes a wrong offset on pages that
// stack every section in one huge lazy child, so the page jump is
// computed from the target rect directly.
//
// Dependencies: flutter_test only. No production code, no network.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ExpansionTile;

/// Whether [finder] matches anything. A `.first` finder throws
/// instead of evaluating empty when nothing matches yet.
bool _isBuilt(Finder finder) {
  try {
    return finder.evaluate().isNotEmpty;
  } on StateError {
    return false;
  }
}

/// Vertical scrollables currently in the tree, topmost route last.
List<ScrollableState> _verticalScrollables(WidgetTester tester) {
  final states = <ScrollableState>[];
  for (final element in find.byType(Scrollable).evaluate()) {
    final state = (element as StatefulElement).state as ScrollableState;
    if (state.position.axis == Axis.vertical) states.add(state);
  }
  return states;
}

/// Jumps the topmost vertical scrollable in viewport steps, from
/// the top, until [finder] is built. Falls back to earlier
/// scrollables (underlying routes) only if the topmost one cannot
/// build it.
Future<void> scrollUntilBuiltAtPhoneHeight(
  WidgetTester tester,
  Finder finder,
) async {
  if (_isBuilt(finder)) return;
  final candidates = _verticalScrollables(tester).reversed.toList();
  for (final state in candidates) {
    final position = state.position;
    if (!position.hasContentDimensions) continue;
    position.jumpTo(0);
    await tester.pump(const Duration(milliseconds: 50));
    // Step by one viewport: built ranges stay contiguous even
    // with a zero cache extent, so nothing is skipped. Then
    // step back up: content that finished loading during the
    // downward pass may sit above the final position.
    for (final direction in [1, -1]) {
      for (var i = 0; i < 300 && !_isBuilt(finder); i++) {
        final target =
            (position.pixels + direction * position.viewportDimension).clamp(
              0.0,
              position.maxScrollExtent,
            );
        if (target == position.pixels) break;
        position.jumpTo(target);
        await tester.pump(const Duration(milliseconds: 50));
      }
      if (_isBuilt(finder)) return;
    }
  }
}

/// Scrolls until [finder] sits inside the viewport. Inside a
/// dialog the dialog's own scroll view is the right one to move;
/// on a page the jump is rect-based (see file header).
Future<void> revealAtPhoneHeight(WidgetTester tester, Finder finder) async {
  await scrollUntilBuiltAtPhoneHeight(tester, finder);
  if (!_isBuilt(finder)) return;
  final target = finder.first;
  for (var i = 0; i < 8; i++) {
    final rect = tester.getRect(target);
    final viewWidth =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    final viewHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    // The target must sit inside its own scroll viewport, not
    // just inside the screen: a dialog row clipped by the dialog
    // content area still has an on-screen rect, but its center
    // is covered by the dialog actions and cannot be tapped.
    final ancestors = find
        .ancestor(of: target, matching: find.byType(Scrollable))
        .evaluate()
        .toList();
    ScrollableState? verticalOwner;
    ScrollableState? horizontalOwner;
    for (final element in ancestors) {
      final state = (element as StatefulElement).state as ScrollableState;
      if (state.position.axis == Axis.vertical) {
        verticalOwner ??= state;
      } else {
        horizontalOwner ??= state;
      }
    }
    Rect? viewportOf(ScrollableState? state) =>
        state == null ? null : tester.getRect(find.byWidget(state.widget));
    final verticalViewport = viewportOf(verticalOwner);
    final horizontalViewport = viewportOf(horizontalOwner);
    final topBound = verticalViewport?.top ?? 0;
    final bottomBound = verticalViewport?.bottom ?? viewHeight;
    final leftBound = horizontalViewport?.left ?? 0;
    final rightBound = horizontalViewport?.right ?? viewWidth;
    // A target taller/wider than its viewport can never fit
    // whole; centering it is enough for a tap.
    final verticalOff = rect.height <= bottomBound - topBound
        ? rect.top < topBound || rect.bottom > bottomBound
        : rect.center.dy < topBound || rect.center.dy > bottomBound;
    final horizontalOff = rect.width <= rightBound - leftBound
        ? rect.left < leftBound || rect.right > rightBound
        : rect.center.dx < leftBound || rect.center.dx > rightBound;
    if (!verticalOff && !horizontalOff) return;
    final owner = verticalOff ? verticalOwner : horizontalOwner;
    if (owner == null) {
      await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
      await tester.pump(const Duration(milliseconds: 300));
      return;
    }
    final position = owner.position;
    final delta = position.axis == Axis.vertical
        ? rect.center.dy - (topBound + bottomBound) / 2
        : rect.center.dx - (leftBound + rightBound) / 2;
    final next = (position.pixels + delta).clamp(0.0, position.maxScrollExtent);
    if (next == position.pixels) return;
    position.jumpTo(next);
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Reveals [finder] at phone height, then taps it. The caller
/// settles afterwards (each probe owns its settle timing).
Future<void> tapAtPhoneHeight(WidgetTester tester, Finder finder) async {
  // Dismiss text-field focus first: the first tap outside a
  // focused field only unfocuses it and never reaches the
  // target, and the focus scroll animation must finish before
  // the reveal jump or the tap is swallowed.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 600));
  await revealAtPhoneHeight(tester, finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder.first, warnIfMissed: false);
}

/// The page-level vertical scrollable: the one with the largest
/// extent. Nested zero-extent scrollables (chips, alerts) sit
/// later in the tree and must not shadow the page.
ScrollableState? _pageScrollable(WidgetTester tester) {
  ScrollableState? best;
  for (final state in _verticalScrollables(tester)) {
    if (best == null ||
        state.position.maxScrollExtent > best.position.maxScrollExtent) {
      best = state;
    }
  }
  return best;
}

/// Scrolls the page-level vertical scrollable from top to bottom in
/// viewport steps, asserting no layout exception at any step, so
/// below-fold sections are layout-probed at phone height instead
/// of being built all at once by an inflated viewport.
Future<void> expectNoOverflowScrollingThroughPage(
  WidgetTester tester, {
  required String reason,
}) async {
  final page = _pageScrollable(tester);
  if (page == null) {
    expect(tester.takeException(), isNull, reason: reason);
    return;
  }
  final position = page.position;
  position.jumpTo(0);
  await tester.pump(const Duration(milliseconds: 100));
  expect(tester.takeException(), isNull, reason: reason);
  for (var i = 0; i < 300; i++) {
    final target = (position.pixels + 500).clamp(0.0, position.maxScrollExtent);
    if (target == position.pixels) break;
    position.jumpTo(target);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull, reason: reason);
  }
}

/// Expands every expansion tile on the page at phone height:
/// tiles below the fold are not built until scrolled to, so this
/// walks the page top to bottom, expanding each tile once
/// (tracked by its title text so a rebuilt tile is not toggled
/// shut again).
Future<void> expandAllTilesAtPhoneHeight(WidgetTester tester) async {
  final expandedTitles = <String>{};
  for (var pass = 0; pass < 3; pass++) {
    final page = _pageScrollable(tester);
    if (page == null) return;
    final position = page.position;
    position.jumpTo(0);
    await tester.pump(const Duration(milliseconds: 100));
    var expandedThisPass = false;
    for (var step = 0; step < 300; step++) {
      for (final element in find.byType(ExpansionTile).evaluate().toList()) {
        final tile = element.widget as ExpansionTile;
        final title = tile.title;
        final titleText = title is Text ? (title.data ?? '') : '$title';
        if (!expandedTitles.add(titleText)) continue;
        expandedThisPass = true;
        await tapAtPhoneHeight(tester, find.byWidget(tile));
        await tester.pump(const Duration(milliseconds: 400));
      }
      final target = (position.pixels + 500).clamp(
        0.0,
        position.maxScrollExtent,
      );
      if (target == position.pixels) break;
      position.jumpTo(target);
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (!expandedThisPass) return;
  }
}

/// Scrolls the topmost vertical scrollable to its bottom, so
/// rows that share a label with a summary section above them
/// are built before a last-match finder is resolved.
Future<void> scrollPageToBottomAtPhoneHeight(WidgetTester tester) async {
  final page = _pageScrollable(tester);
  if (page == null) return;
  final position = page.position;
  // Lazy lists grow their extent as rows build, so jump to the
  // current bottom repeatedly until it stops moving.
  for (var i = 0; i < 60; i++) {
    final before = position.pixels;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 100));
    if (position.pixels == before &&
        position.pixels >= position.maxScrollExtent) {
      break;
    }
  }
}
