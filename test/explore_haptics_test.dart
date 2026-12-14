import 'package:ai_qari_project/features/explore/services/explore_haptics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ai_qari/explore');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test(
    'Android uses explicit pulses and passes the completion strength',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      expect(await ExploreHaptics.available(), isTrue);
      expect(await ExploreHaptics.pulse(), isTrue);
      expect(await ExploreHaptics.pulse(complete: true), isTrue);
      expect(calls.map((call) => call.method), [
        'hapticsAvailable',
        'hapticPulse',
        'hapticPulse',
      ]);
      expect(calls[1].arguments, {'complete': false});
      expect(calls[2].arguments, {'complete': true});
    },
  );

  test(
    'Unsupported hardware and missing or rejected channels fail safely',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(channel, (_) async => false);
      expect(await ExploreHaptics.available(), isFalse);
      expect(await ExploreHaptics.pulse(), isFalse);
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: 'UNAVAILABLE'),
      );
      expect(await ExploreHaptics.available(), isFalse);
      expect(await ExploreHaptics.pulse(), isFalse);
      messenger.setMockMethodCallHandler(channel, null);
      expect(await ExploreHaptics.available(), isFalse);
      expect(await ExploreHaptics.pulse(), isFalse);
    },
  );

  test('iOS retains supported Flutter impact feedback', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    expect(await ExploreHaptics.available(), isTrue);
    expect(await ExploreHaptics.pulse(), isTrue);
    expect(await ExploreHaptics.pulse(complete: true), isTrue);
    expect(calls.map((call) => call.arguments), [
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.mediumImpact',
    ]);
  });

  test('Desktop does not invoke the Android channel', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw StateError('Unexpected Android call'),
    );
    expect(await ExploreHaptics.available(), isFalse);
    expect(await ExploreHaptics.pulse(), isFalse);
  });
}
