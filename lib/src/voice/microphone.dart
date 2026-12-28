import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// False on iOS when the app's `Info.plist` has no
/// `NSMicrophoneUsageDescription`: iOS ends an app that asks for the
/// microphone without one, so it must not be offered. Read once.
final bool microphoneDeclared = _declared();

bool _declared() {
  if (!Platform.isIOS) return true;
  final declared = declaresMicrophone(File('${File(Platform.resolvedExecutable).parent.path}/Info.plist'));
  if (!declared) {
    debugPrint('zehn_intelligence: no microphone in the chat: NSMicrophoneUsageDescription is missing from Info.plist');
  }
  return declared;
}

/// Whether [infoPlist] has the key. One that can't be read says nothing
/// against it.
@visibleForTesting
bool declaresMicrophone(File infoPlist) {
  try {
    // XML or binary, a key is in it as plain ASCII.
    return latin1.decode(infoPlist.readAsBytesSync()).contains('NSMicrophoneUsageDescription');
  } on FileSystemException {
    return true;
  }
}
