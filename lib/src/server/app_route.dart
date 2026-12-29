import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_navigator.dart';
import 'app_screen.dart';

/// Opens the screen at [path] in the app, with no code of the app's and no
/// dependency on its router package. The user must be able to go back to
/// where they asked:
///
/// - **go_router**: the screen is pushed over the open one. A screen inside a
///   shell (a tab of the bottom bar) is gone to, as the bar itself does.
/// - **Any other app**: the way a deep link does, `pushRouteInformation` on
///   the navigation channel. A `MaterialApp`'s named routes push it; another
///   `Router` goes to the path.
///
/// What `ZehnIntelligence.start(dio: …)` opens a screen with: the server
/// sends the path already filled (`/venues/a1`).
void openAppRoute(String path) {
  if (_pushWithGoRouter(path)) return;
  final message = const JSONMethodCodec().encodeMethodCall(
    MethodCall('pushRouteInformation', <String, Object?>{'location': path, 'state': null}),
  );
  ServicesBinding.instance.channelBuffers.push(SystemChannels.navigation.name, message, (_) {});
}

/// go_router takes a deep link for `go`, which drops the screens under it: no
/// back button and no swipe on a screen outside the tabs. False when the app's
/// router isn't go_router, or the screen is inside a shell.
bool _pushWithGoRouter(String path) {
  // `GoRouter`, called by name: the SDK doesn't depend on the package.
  final dynamic router = ZiAppNavigator.routerConfig();
  if (router == null) return false;
  try {
    // ignore: avoid_dynamic_calls
    final matches = router.configuration.findMatch(Uri.parse(path)).matches as List<Object?>;
    if (matches.isNotEmpty && _isShell(matches.last)) return false;
    final open = ZiAppNavigator.router();
    if (open != null && ZiOpenScreen.locationOf(open) == path) return true; // it is the open screen
    // ignore: avoid_dynamic_calls
    final pushed = router.push(path) as Future<Object?>;
    unawaited(pushed.then((_) {}, onError: (Object e) => debugPrint('zehn_intelligence: "$path" could not open: $e')));
    return true;
  } on Object {
    return false;
  }
}

/// Only a shell's match holds matches of its own.
bool _isShell(dynamic match) {
  try {
    // ignore: avoid_dynamic_calls
    return match.matches is List;
  } on NoSuchMethodError {
    return false;
  }
}
