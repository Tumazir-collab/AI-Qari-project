import 'helpers/ambient_mascot_motion.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../tool/courtyard_preview.dart';

void main() {
  useReducedMotionForAmbientMascots();
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  setUpAll(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'com.llfbandit.record/messages',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers/events',
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(channel),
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
  final requestedScreens = Platform.environment['QARI_CAPTURE_SCREENS']?.split(
    ',',
  );
  for (final width in [390.0, 1000.0]) {
    for (final screen in [
      'splash',
      'parent',
      'stars',
      'preparation',
      'practice',
      'lesson',
      'settings',
      'account',
      'defaults',
      'learner-settings',
      'plan',
      'progress',
      'learn',
      'completion',
      'profile',
      'login',
      'signup',
      'reset',
      'preview',
      'learner-edit',
      'takhti-completion',
    ]) {
      if (requestedScreens != null && !requestedScreens.contains(screen)) {
        continue;
      }
      testWidgets('review $screen at $width', (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        debugDisableShadows = false;
        addTearDown(() => debugDisableShadows = true);
        await tester.runAsync(() async {
          await (FontLoader('MaterialIcons')
                ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
              .load();
          await (FontLoader(
            'Merienda',
          )..addFont(rootBundle.load('fonts/Merienda.ttf'))).load();
          for (final font in ['Roboto', 'NotoNaskhArabic']) {
            await (FontLoader(
              font,
            )..addFont(rootBundle.load('fonts/$font-Regular.ttf'))).load();
          }
        });
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: CourtyardPreview(initialScreen: screen),
          ),
        );
        if (screen == 'splash') {
          await tester.pump(const Duration(seconds: 1));
        } else {
          await tester.pumpAndSettle();
        }
        await tester.runAsync(() async {
          final context = tester.element(find.byType(Scaffold).first);
          await precacheImage(
            const AssetImage('assets/images/qari-mint-mark.webp'),
            context,
          );
          await Future<void>.delayed(const Duration(milliseconds: 250));
        });
        if (screen == 'splash') {
          await tester.pump(const Duration(seconds: 1));
        } else {
          await tester.pumpAndSettle(const Duration(seconds: 1));
        }
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory(
            Platform.environment['QARI_CAPTURE_DIR'] ??
                '.impeccable/review/playful-scenes',
          );
          dir.createSync(recursive: true);
          File(
            '${dir.path}/$screen-${width.toInt()}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
        debugDisableShadows = true;
      });
    }
  }
}
