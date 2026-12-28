import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:zehn_intelligence/src/server/auth/token_source.dart';
import 'package:zehn_intelligence/src/server/runtime.dart';
import 'package:zehn_intelligence/zehn_intelligence.dart';

/// `setLanguage`, `setUser` and `clearUser` called before the assistant is started.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zi_early');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(paths, (_) async => dir.path);
    PackageInfo.setMockInitialValues(
      appName: 'Shop', packageName: 'uz.shop', version: '1.0.0', buildNumber: '1', buildSignature: '');
  });

  tearDown(() async {
    ZiRuntime.instance = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(paths, null);
    await dir.delete(recursive: true);
  });

  Future<ZiRuntime> start({String? userToken}) async {
    await ZehnIntelligence.init(
      token: 'zi_test_abc',
      consoleUrl: Uri.parse('http://localhost:1'),
      userToken: userToken == null ? null : () => userToken,
    );
    return ZiRuntime.instance!;
  }

  test('the assistant starts in the language, the last one given', () async {
    ZehnIntelligence.setLanguage('en');
    ZehnIntelligence.setLanguage('uz');
    final runtime = await start();
    expect(runtime.language, 'uz');
    ZehnIntelligence.setLanguage('ru');
    expect(runtime.language, 'ru');
  });

  test('the assistant starts with the user, and gets a new token when theirs expired', () async {
    ZehnIntelligence.setUser('zehn-A');
    ZehnIntelligence.setUser('zehn-B', onTokenExpired: () => 'zehn-B2');
    final runtime = await start();
    expect(await runtime.tokens.token(), 'zehn-B');
    expect(await runtime.tokens.refresh(), 'zehn-B2');
  });

  test('signedIn counts too', () async {
    ZehnIntelligence.signedIn(token: 'zehn-A');
    expect(await (await start()).tokens.token(), 'zehn-A');
  });

  test('a user signed out before the start is not taken', () async {
    ZehnIntelligence.setUser('zehn-A');
    ZehnIntelligence.clearUser();
    expect((await start()).tokens, isA<AnonymousTokenSource>());
  });

  test("init's own userToken, the later word, wins", () async {
    ZehnIntelligence.setUser('zehn-A');
    expect(await (await start(userToken: 'zehn-B')).tokens.token(), 'zehn-B');
  });

  test('what was given is used once: a later start does not bring the last user back', () async {
    ZehnIntelligence.setUser('zehn-A');
    ZehnIntelligence.setLanguage('en');
    await start();
    ZiRuntime.instance = null;
    final next = await start();
    expect(next.tokens, isA<AnonymousTokenSource>());
  });
}
