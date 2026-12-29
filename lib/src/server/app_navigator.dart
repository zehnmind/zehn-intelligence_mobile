import 'dart:collection';

import 'package:flutter/widgets.dart';

/// The app's own navigator and router, found in the widget tree: no code of
/// the app's and no dependency on its router package.
///
/// They are the ones its `WidgetsApp` (a `MaterialApp`, a `CupertinoApp`)
/// builds. Not simply the first in the tree: a tool the app puts around its
/// screens in `builder` (a network inspector's panel) may have a navigator of
/// its own, less deep than the app's.
abstract final class ZiAppNavigator {
  /// The app's root navigator. Null until it is there (a splash in `builder`
  /// can hold it back). Without a `WidgetsApp`: the first [NavigatorState]
  /// from the root element, breadth first, so a nested one (deeper) never wins.
  static NavigatorState? root() {
    final root = WidgetsBinding.instance.rootElement;
    if (root == null) return null;
    final app = _app(root);
    if (app == null) return _navigatorIn(root);
    final widget = app.widget as WidgetsApp;
    if (_delegateOf(widget) == null) {
      // The key `WidgetsApp` gives its navigator when the app gives none.
      final key = widget.navigatorKey ?? GlobalObjectKey<NavigatorState>((app as StatefulElement).state);
      return key.currentState;
    }
    final router = _routerIn(app);
    return router == null ? null : _navigatorIn(router);
  }

  /// The app's [Router]; null when it has none, or none yet.
  static Router<Object?>? router() {
    final app = _appElement();
    return app == null ? null : _routerIn(app)?.widget as Router<Object?>?;
  }

  /// What the app gave `MaterialApp.router` as its `routerConfig`: with
  /// go_router, the `GoRouter` itself.
  static RouterConfig<Object>? routerConfig() => (_appElement()?.widget as WidgetsApp?)?.routerConfig;

  static Element? _appElement() {
    final root = WidgetsBinding.instance.rootElement;
    return root == null ? null : _app(root);
  }

  /// The outermost `WidgetsApp` that has screens; one with only a `builder` has none.
  static Element? _app(Element root) => _first(root, (element) => switch (element.widget) {
    final WidgetsApp app =>
      _delegateOf(app) != null ||
          app.home != null ||
          (app.routes?.isNotEmpty ?? false) ||
          app.onGenerateRoute != null ||
          app.onUnknownRoute != null,
    _ => false,
  });

  static RouterDelegate<Object>? _delegateOf(WidgetsApp app) => app.routerDelegate ?? app.routerConfig?.routerDelegate;

  static Element? _routerIn(Element app) {
    final delegate = _delegateOf(app.widget as WidgetsApp);
    if (delegate == null) return null;
    return _first(app, (element) => switch (element.widget) {
      final Router<Object?> router => identical(router.routerDelegate, delegate),
      _ => false,
    });
  }

  static NavigatorState? _navigatorIn(Element from) {
    final found = _first(from, (element) => element is StatefulElement && element.state is NavigatorState);
    return (found as StatefulElement?)?.state as NavigatorState?;
  }

  /// The first element that passes [test], from [from] down, breadth first.
  static Element? _first(Element from, bool Function(Element) test) {
    final queue = Queue<Element>()..add(from);
    while (queue.isNotEmpty) {
      final element = queue.removeFirst();
      if (test(element)) return element;
      element.visitChildren(queue.add);
    }
    return null;
  }
}
