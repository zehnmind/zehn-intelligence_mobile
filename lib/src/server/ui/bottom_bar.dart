import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoTabBar;
import 'package:flutter/material.dart';

/// How much of the bottom of [overlay] the open screen's own bars take, the
/// home indicator's room under them included; 0 when the screen has none.
/// [overlay] is the app's root navigator's: what the SDK's button must keep
/// clear of is measured, not guessed.
///
/// A bar is what a `Scaffold` has as its `bottomNavigationBar` (tabs, or a
/// panel with a "Buy" button), or a tab bar put in the screen by hand. Only
/// screens on stage count: not one under an opaque screen, not a hidden tab.
/// Lists and pages that scroll are not looked into.
double ziBottomBarHeight(OverlayState overlay) {
  final area = overlay.context.findRenderObject();
  if (area is! RenderBox || !area.hasSize) return 0;
  final height = area.size.height;
  final slots = Set<Widget>.identity();
  final bars = <Rect>[];

  void look(Element element) {
    final widget = element.widget;
    if (widget is Viewport || widget is ShrinkWrappingViewport) return;
    if (slots.contains(widget) ||
        widget is NavigationBar ||
        widget is BottomNavigationBar ||
        widget is BottomAppBar ||
        widget is CupertinoTabBar) {
      final box = element.renderObject;
      if (box is RenderBox && box.attached && box.hasSize && !box.size.isEmpty) {
        bars.add(MatrixUtils.transformRect(box.getTransformTo(area), Offset.zero & box.size));
      }
      return;
    }
    if (widget is Scaffold && widget.bottomNavigationBar != null) slots.add(widget.bottomNavigationBar!);
    // In every build mode, whatever its name: `Overlay` and `Offstage` leave out what isn't shown.
    element.debugVisitOnstageChildren(look);
  }

  look(overlay.context as Element);

  // From the bottom up: a bar counts when it stands on the screen's edge or on
  // another bar (a tab's own panel over the tabs), and not higher than half the screen.
  bars.sort((a, b) => b.bottom.compareTo(a.bottom));
  var top = height;
  for (final bar in bars) {
    if (bar.bottom >= top - _gap && bar.top > height / 2) top = math.min(top, bar.top);
  }
  return height - top;
}

/// How far from the edge a floating bar may stand.
const _gap = 40.0;
