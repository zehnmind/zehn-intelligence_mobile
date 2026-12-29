import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zehn_intelligence/src/voice/microphone.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('zi_plist'));
  tearDown(() => dir.deleteSync(recursive: true));

  File plist(List<int> bytes) => File('${dir.path}/Info.plist')..writeAsBytesSync(bytes);

  test('the key in an XML Info.plist', () {
    const key = '<key>NSMicrophoneUsageDescription</key><string>Ovoz bilan so‘rang</string>';
    expect(declaresMicrophone(plist(utf8.encode('<plist version="1.0"><dict>$key</dict></plist>'))), isTrue);
    expect(declaresMicrophone(plist(utf8.encode('<plist version="1.0"><dict></dict></plist>'))), isFalse);
  });

  // As Xcode puts it in the app; made with plutil -convert binary1.
  test('the key in a binary Info.plist', () {
    const withKey =
        'YnBsaXN0MDDRAQJfEBxOU01pY3JvcGhvbmVVc2FnZURlc2NyaXB0aW9ubxASAE8AdgBvAHoAIABiAGkAbABhAG4AIABzAG8gGAByAGEAbgBnCAsqAAAAAAAAAQEAAAAAAAAAAwAAAAAAAAAAAAAAAAAAAFE=';
    const without = 'YnBsaXN0MDDRAQJcQ0ZCdW5kbGVOYW1lZQQUBF4EOgQ+BD0ICxgAAAAAAAABAQAAAAAAAAADAAAAAAAAAAAAAAAAAAAAIw==';
    expect(declaresMicrophone(plist(base64.decode(withKey))), isTrue);
    expect(declaresMicrophone(plist(base64.decode(without))), isFalse);
  });

  test('an Info.plist that can not be read does not take the microphone away', () {
    expect(declaresMicrophone(File('${dir.path}/none.plist')), isTrue);
  });
}
