import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ExploreHaptics {
  static const _channel = MethodChannel('ai_qari/explore');

  static Future<bool> available() async {
    if (kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.iOS) return true;
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('hapticsAvailable') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> pulse({bool complete = false}) async {
    if (kIsWeb) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _channel.invokeMethod<bool>('hapticPulse', {
              'complete': complete,
            }) ??
            false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        if (complete) {
          await HapticFeedback.mediumImpact();
        } else {
          await HapticFeedback.lightImpact();
        }
        return true;
      }
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
    return false;
  }
}
