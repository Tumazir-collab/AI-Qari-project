import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/explore_screen.dart';
import 'package:ai_qari_project/shared/widgets/misc/qari_mascot.dart';
import '../tool/courtyard_preview.dart' as preview;

// These timings measure host framework and codec work.
void main() {
  if (Platform.environment['QARI_PROFILE_RUNTIME'] != '1') return;
  final results = <Map<String, Object>>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in [
      'com.llfbandit.record/messages',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers/events',
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers'),
      (call) async {
        if (call.method == 'create') {
          final id = (call.arguments as Map)['playerId'];
          messenger.setMockMethodCallHandler(
            MethodChannel('xyz.luan/audioplayers/events/$id'),
            (_) async => null,
          );
        }
        return null;
      },
    );
  });
  for (final scenario in [
    'first-explore',
    'lesson-scroll',
    'mascot-animation',
  ]) {
    testWidgets('profile $scenario', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      final start = Stopwatch()..start();
      final Widget surface = switch (scenario) {
        'first-explore' => ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: ExploreScreen()),
          ),
        ),
        'lesson-scroll' => const preview.CourtyardPreview(
          initialScreen: 'lesson',
        ),
        _ => MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(child: QariMascot(width: 160, height: 160)),
          ),
        ),
      };
      await tester.pumpWidget(surface);
      for (var attempt = 0; attempt < 100; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
        if (scenario != 'first-explore' ||
            find.byKey(const ValueKey('explore-quran')).evaluate().isNotEmpty) {
          break;
        }
      }
      if (scenario == 'first-explore') {
        expect(find.byKey(const ValueKey('explore-quran')), findsOneWidget);
      }
      final firstContentMicros = start.elapsedMicroseconds;
      await tester.runAsync(() async {
        final images = tester.widgetList<Image>(find.byType(Image)).toList();
        final context = tester.element(find.byType(Scaffold).first);
        await Future.wait(
          images.map((image) => precacheImage(image.image, context)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      await tester.pump(const Duration(milliseconds: 16));
      final samples = <int>[];
      var scheduled = 0;
      final scrollOffsets = <double>[];
      for (var frame = 0; frame < 120; frame++) {
        if (scenario == 'lesson-scroll' && frame % 20 == 0) {
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -200),
          );
          scrollOffsets.add(
            tester
                .state<ScrollableState>(find.byType(Scrollable).first)
                .position
                .pixels,
          );
        }
        if (tester.binding.hasScheduledFrame) scheduled++;
        final timer = Stopwatch()..start();
        await tester.pump(const Duration(milliseconds: 16));
        samples.add(timer.elapsedMicroseconds);
      }
      samples.sort();
      if (scenario == 'lesson-scroll') {
        expect(scrollOffsets.last, greaterThan(0));
      }
      expect(tester.takeException(), isNull);
      results.add({
        'scenario': scenario,
        'logicalViewport': '390x844',
        'dpr': 3,
        'firstContentMicros': firstContentMicros,
        'pumpSamples': samples.length,
        'medianPumpMicros': samples[samples.length ~/ 2],
        'p95PumpMicros': samples[(samples.length * .95).floor()],
        'scheduledFrameCount': scheduled,
        'imageCacheBytes': PaintingBinding.instance.imageCache.currentSizeBytes,
        'scrollOffsets': scrollOffsets,
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
    });
  }
  tearDownAll(() {
    final file = File('output/runtime-fixture-profile.json');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'environment':
            'Flutter widget-test host; mocked audio; no device/GPU timing claim',
        'scenarios': results,
      }),
    );
    // ignore: avoid_print
    print('RUNTIME_FIXTURE_PROFILE:${jsonEncode(results)}');
  });
}
