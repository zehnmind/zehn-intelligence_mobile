import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zehn_intelligence/src/server/app_route.dart';

void main() {
  /// The app's handler of the navigation channel runs on real time.
  Future<void> open(WidgetTester tester, String path) async {
    await tester.runAsync(() async {
      openAppRoute(path);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  Widget screen(String name) => Scaffold(appBar: AppBar(title: Text(name)));

  GoRoute route(String path, {GlobalKey<NavigatorState>? over}) => GoRoute(
    path: path,
    parentNavigatorKey: over,
    builder: (_, state) => screen(state.uri.path),
  );

  Widget bar(Widget child) => Scaffold(body: child, bottomNavigationBar: const SizedBox(height: 56, child: Text('the bar')));

  /// Two tabs in a bottom bar, and screens over them.
  GoRouter tabs({required bool stateful, GoRouterRedirect? redirect}) {
    final root = GlobalKey<NavigatorState>();
    final router = GoRouter(
      navigatorKey: root,
      initialLocation: '/home',
      redirect: redirect,
      routes: [
        if (stateful)
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => bar(shell),
            branches: [
              StatefulShellBranch(routes: [route('/home')]),
              StatefulShellBranch(routes: [route('/menu')]),
            ],
          )
        else
          ShellRoute(builder: (_, _, child) => bar(child), routes: [route('/home'), route('/menu')]),
        route('/loyalty', over: root),
        route('/orders/:id', over: root),
        route('/sign-in', over: root),
      ],
    );
    addTearDown(router.dispose);
    return router;
  }

  for (final stateful in [false, true]) {
    group('go_router, tabs in a ${stateful ? 'StatefulShellRoute' : 'ShellRoute'}', () {
      testWidgets('a screen over the tabs has a way back to where the user asked', (tester) async {
        await tester.pumpWidget(MaterialApp.router(routerConfig: tabs(stateful: stateful)));
        await open(tester, '/loyalty');
        expect(find.text('/loyalty'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text('/home'), findsOneWidget);
        expect(find.text('/loyalty'), findsNothing);
      });

      testWidgets('one more over it goes back one at a time', (tester) async {
        await tester.pumpWidget(MaterialApp.router(routerConfig: tabs(stateful: stateful)));
        await open(tester, '/loyalty');
        await open(tester, '/orders/7');
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text('/loyalty'), findsOneWidget);
        expect(find.byType(BackButton), findsOneWidget);
      });

      testWidgets('a tab is switched to, from a tab and from a screen over the tabs', (tester) async {
        await tester.pumpWidget(MaterialApp.router(routerConfig: tabs(stateful: stateful)));
        await open(tester, '/menu');
        expect(find.text('/menu'), findsOneWidget);
        expect(find.byType(BackButton), findsNothing);
        await open(tester, '/loyalty');
        await open(tester, '/home');
        expect(tester.takeException(), isNull);
        expect(find.text('/home'), findsOneWidget);
        expect(find.text('the bar'), findsOneWidget);
        expect(find.byType(BackButton), findsNothing);
      });

      testWidgets('the screen that is open already is not opened again', (tester) async {
        final router = tabs(stateful: stateful);
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await open(tester, '/loyalty');
        await open(tester, '/loyalty');
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text('/home'), findsOneWidget);
      });
    });
  }

  testWidgets("the app's redirect still decides (a guard before sign-in)", (tester) async {
    final router = tabs(stateful: false, redirect: (_, state) => state.uri.path == '/loyalty' ? '/sign-in' : null);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await open(tester, '/loyalty');
    expect(find.text('/sign-in'), findsOneWidget);
    expect(find.text('/loyalty'), findsNothing);
  });

  testWidgets('a router the SDK does not know gets a deep link', (tester) async {
    final router = tabs(stateful: false);
    // Its parts, not the `GoRouter`: what another package's config looks like.
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: RouterConfig<Object>(
          routerDelegate: router.routerDelegate,
          routeInformationParser: router.routeInformationParser,
          routeInformationProvider: router.routeInformationProvider,
        ),
      ),
    );
    await open(tester, '/loyalty');
    expect(find.text('/loyalty'), findsOneWidget);
  });
}
