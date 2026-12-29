import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import '../app_navigator.dart';
import '../app_screen.dart';
import '../runtime.dart';
import 'bottom_bar.dart';
import 'launcher_button.dart';
import 'strings.dart';

/// The SDK's own button, drawn over the app with no code of the app's:
/// `ZehnIntelligence.start(dio: …)` puts it in the root navigator's overlay,
/// found from `WidgetsBinding.instance.rootElement` once the app has drawn a
/// frame. Until the app has a navigator (a splash before `MaterialApp`), it
/// looks again at each frame the app draws.
///
/// It shows while the assistant is available (nothing published hides it),
/// the chat isn't open, there is a config to go by, and the screen that is
/// open is one the config's `button` rule shows it on: the SDK follows the
/// open screen ([ZiOpenScreen]) and shows or hides the button at every change.
abstract final class ZiAssistantOverlay {
  static OverlayEntry? _entry;
  static ZiOpenScreen? _screen;
  static bool _looking = false;

  /// Whether the button is in an overlay.
  static bool get isInstalled => _entry != null;

  /// Puts the button over the app, once; called again, it does nothing.
  static void install() {
    if (_entry != null || _looking) return;
    _looking = true;
    WidgetsBinding.instance.addPostFrameCallback(_look);
  }

  static void _look(Duration _) {
    if (!_looking) return;
    final navigator = ZiAppNavigator.root();
    final overlay = navigator?.overlay;
    if (navigator == null || overlay == null) {
      // Not yet: at the next frame the app draws (no frame is asked for).
      WidgetsBinding.instance.addPostFrameCallback(_look);
      return;
    }
    _looking = false;
    final screen = _screen = ZiOpenScreen(navigator)..start();
    final entry = _entry = OverlayEntry(builder: (_) => ZiFloatingAssistant(screen: screen));
    overlay.insert(entry);
  }

  /// The button left the tree: if its overlay went away (the app built a new
  /// navigator), it goes into the new one after this frame.
  static void _left() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final entry = _entry;
      if (entry == null || entry.mounted) return;
      _entry = null;
      // It followed the old navigator; the new one gets its own.
      _screen?.dispose();
      _screen = null;
      install();
    });
  }

  /// Takes the button away (tests).
  @visibleForTesting
  static void remove() {
    final entry = _entry;
    _entry = null;
    _looking = false;
    if (entry != null && entry.mounted) entry.remove();
    _screen?.dispose();
    _screen = null;
  }
}

/// The floating button: draggable, snapped to the nearest side, above the
/// keyboard and clear of the open screen's bottom bar, if it has one.
class ZiFloatingAssistant extends StatefulWidget {
  const ZiFloatingAssistant({super.key, this.screen});

  /// The open screen of the app; null when none is followed, and every
  /// screen is then one that isn't known (the button shows).
  final ZiOpenScreen? screen;

  static const size = 56.0;
  static const margin = 16.0;

  /// Its first place: the end side, above where an app keeps its own
  /// floating button.
  static const aboveAppButton = 72.0;

  @override
  State<ZiFloatingAssistant> createState() => _ZiFloatingAssistantState();
}

class _ZiFloatingAssistantState extends State<ZiFloatingAssistant> with WidgetsBindingObserver {
  /// Where the user left it, as a share of the free room (0 to 1 across and
  /// down), so it keeps its place when the screen turns; null: its first place.
  Offset? _place;
  bool _dragging = false;
  bool _chatOpen = false;
  Offset? _dragAt;

  /// What the open screen's bottom bar takes ([ziBottomBarHeight]).
  double _bottomBar = 0;
  Timer? _nextLook;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bottomBar = _measureBottomBar();
    WidgetsBinding.instance.addPostFrameCallback(_afterFrame);
  }

  double _measureBottomBar() {
    final overlay = context.findAncestorStateOfType<OverlayState>();
    return overlay == null ? 0 : ziBottomBarHeight(overlay);
  }

  /// A bar comes and goes with the screens, and within one (a cart that got
  /// empty), and nobody tells: it is looked at again shortly after the app
  /// drew, not at each frame (the button's own bubble draws all the time).
  void _afterFrame(Duration _) {
    if (!mounted) return;
    _nextLook ??= Timer(const Duration(milliseconds: 150), () {
      _nextLook = null;
      if (!mounted || _chatOpen) return;
      final height = _measureBottomBar();
      if ((height - _bottomBar).abs() > 0.5) setState(() => _bottomBar = height);
    });
    WidgetsBinding.instance.addPostFrameCallback(_afterFrame);
  }

  /// Back in the foreground: with the button hidden the chat can't open, so
  /// this is where a config that could not load (offline, a 5xx) is tried again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(ZiRuntime.instance?.retryConfig());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nextLook?.cancel();
    ZiAssistantOverlay._left();
    super.dispose();
  }

  Future<void> _open(ZiRuntime runtime) async {
    if (_chatOpen) return;
    setState(() => _chatOpen = true);
    try {
      await runtime.openChat(context);
    } on Object catch (e) {
      debugPrint('zehn_intelligence: the chat could not open: $e');
    } finally {
      if (mounted) setState(() => _chatOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final runtime = ZiRuntime.instance;
    if (runtime == null) return const SizedBox.shrink();
    // Before any early return: it also redraws the button when the app's
    // language changes, even while the chat is open.
    runtime.readAppLanguage(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        runtime.available,
        runtime.hasConfig,
        runtime.settings,
        ?widget.screen?.path,
      ]),
      builder: (context, _) {
        if (_chatOpen || !runtime.showsButtonOn(widget.screen?.path.value)) return const SizedBox.shrink();
        final media = MediaQuery.of(context);
        return LayoutBuilder(
          builder: (context, constraints) {
            final room = _room(media, constraints.biggest, _bottomBar);
            final place = _place;
            final at =
                _dragAt ??
                (place == null
                    ? Offset(room.right, math.max(room.top, room.bottom - ZiFloatingAssistant.aboveAppButton))
                    : Offset(room.left + place.dx * room.width, room.top + place.dy * room.height));
            final left = at.dx.clamp(room.left, room.right).toDouble();
            final top = at.dy.clamp(room.top, room.bottom).toDouble();
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: _dragging ? Duration.zero : const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  left: left,
                  top: top,
                  child: GestureDetector(
                    // The button follows the finger from where it went down.
                    dragStartBehavior: DragStartBehavior.down,
                    onPanStart: (_) => setState(() {
                      _dragging = true;
                      _dragAt = Offset(left, top);
                    }),
                    onPanUpdate: (details) => setState(() => _dragAt = (_dragAt ?? Offset(left, top)) + details.delta),
                    onPanEnd: (_) => _drop(room),
                    onPanCancel: () => _drop(room),
                    child: ZiLauncherButton(
                      size: ZiFloatingAssistant.size,
                      label: ZiStrings.of(runtime.language).ask,
                      onTap: () => unawaited(_open(runtime)),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Where the button's top-left may be: inside the safe area, above the
  /// keyboard, clear of the screen's [bottomBar].
  static Rect _room(MediaQueryData media, Size area, double bottomBar) {
    const size = ZiFloatingAssistant.size;
    const margin = ZiFloatingAssistant.margin;
    final keyboard = media.viewInsets.bottom;
    final bottomFree = keyboard > 0 ? keyboard : math.max(media.padding.bottom, bottomBar);
    final left = media.padding.left + margin;
    final top = media.padding.top + margin;
    final right = math.max(left, area.width - media.padding.right - margin - size);
    final bottom = math.max(top, area.height - bottomFree - margin - size);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// Let go: to the nearest side, at the height it was dropped.
  void _drop(Rect room) {
    final at = _dragAt;
    setState(() {
      _dragging = false;
      _dragAt = null;
      if (at == null) return;
      final across = (at.dx - room.left) < (room.right - at.dx) ? 0.0 : 1.0;
      final down = room.height <= 0 ? 0.0 : ((at.dy - room.top) / room.height).clamp(0.0, 1.0);
      _place = Offset(across, down);
    });
  }
}
