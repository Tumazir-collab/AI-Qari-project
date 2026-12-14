import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:ai_qari_project/features/lessons/models/child_checklist_item.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_preparation_state.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_takhti.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_preparation_screen.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import '../tool/courtyard_preview.dart' as preview;

class _FiveItems extends preview.PreviewLessons {
  @override
  Future<LessonPreparationState> fetchPreparation(LessonLaunch launch) async {
    final base = await super.fetchPreparation(launch);
    return LessonPreparationState(
      launch: base.launch,
      child: base.child,
      takhti: const QaidaTakhti(
        takhtiNumber: 1,
        title: 'Takhti 1 - Arabic letters',
        description: 'Recognize and read individual Arabic letters clearly.',
        isActive: true,
      ),
      lessonItems: base.lessonItems,
      maxAttempts: base.maxAttempts,
      checklistItems: [
        for (final entry in [
          'Wudu completed',
          'Qaida is ready',
          'Quiet place selected',
          'Sitting properly',
          'Ready to listen',
        ].asMap().entries)
          ChildChecklistItem(
            id: 'check-${entry.key}',
            parentId: 'preview',
            childId: preview.previewChild.id,
            label: entry.value,
            sortOrder: entry.key,
            isActive: true,
          ),
      ],
    );
  }
}

Future<void> pumpChecklist(WidgetTester tester) async {
  for (var frame = 0; frame < 6; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final name in ['Roboto', 'AmiriQuran']) {
      await (FontLoader(
        name,
      )..addFont(rootBundle.load('fonts/$name-Regular.ttf'))).load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final width in [320.0, 390.0]) {
    testWidgets(
      'five checklist entries fit without scrolling at $width and toggle readiness',
      (tester) async {
        if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
          debugDisableShadows = false;
          addTearDown(() => debugDisableShadows = true);
        }
        tester.view.physicalSize = Size(width, width == 320 ? 740 : 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final capture = GlobalKey();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [lessonServiceProvider.overrideWithValue(_FiveItems())],
            child: RepaintBoundary(
              key: capture,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                home: LessonPreparationScreen(launch: preview.previewLaunch),
              ),
            ),
          ),
        );
        await pumpChecklist(tester);
        final scroll = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        expect(scroll.position.maxScrollExtent, 0);
        expect(find.text('Ready to listen').hitTestable(), findsOneWidget);
        final checklist = find.byKey(const ValueKey('preparation-checklist'));
        expect(
          find.descendant(
            of: checklist,
            matching: find.byType(CheckboxListTile),
          ),
          findsNWidgets(5),
        );
        expect(tester.getSize(checklist).height, lessThan(280));
        AppButton ready() => tester.widget<AppButton>(
          find.widgetWithText(AppButton, 'I’m ready'),
        );
        expect(ready().onPressed, isNull);
        expect(find.byType(QariMascot), findsOneWidget);
        if (width == 390) expect(find.text('Let’s prepare'), findsOneWidget);
        final idleController = tester
            .widget<LottieBuilder>(find.byType(LottieBuilder))
            .controller!;
        final beforeCheck = idleController.value;
        await tester.tap(find.text('Wudu completed'));
        await tester.pump();
        expect(idleController.value, closeTo(beforeCheck, .001));
        await tester.pump(const Duration(milliseconds: 80));
        expect(
          tester
              .widgetList<ScaleTransition>(find.byType(ScaleTransition))
              .any((widget) => widget.scale.value > 1),
          isTrue,
        );
        await pumpChecklist(tester);
        for (final label in [
          'Qaida is ready',
          'Quiet place selected',
          'Sitting properly',
          'Ready to listen',
        ]) {
          await tester.tap(find.text(label));
          await pumpChecklist(tester);
        }
        expect(ready().onPressed, isNotNull);
        if (width == 390) expect(find.text('All set!'), findsOneWidget);
        expect(
          tester.widget<AppCard>(checklist).backgroundColor,
          AppColors.primaryContainer,
        );
        expect(tester.widget<AppCard>(checklist).padding, EdgeInsets.zero);
        if (width == 390) {
          final mascots = tester.widgetList<QariMascot>(
            find.byType(QariMascot),
          );
          expect(mascots, hasLength(1));
          expect(
            mascots.every((mascot) => mascot.mood == QariMascotMood.happy),
            isTrue,
          );
        }
        expect(scroll.position.maxScrollExtent, 0);
        if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
          await tester.runAsync(() async {
            await precacheImage(
              AssetImage(AppAssets.qariaTumazir),
              tester.element(find.byType(Scaffold).first),
            );
          });
          await pumpChecklist(tester);
          await tester.runAsync(() async {
            final image =
                await (capture.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final dir = Directory(
              Platform.environment['QARI_CHECKLIST_CAPTURE_DIR'] ??
                  '.impeccable/review/checklist-fix',
            )..createSync(recursive: true);
            File(
              '${dir.path}/checklist-${width.toInt()}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.tap(find.text('Wudu completed'));
        await pumpChecklist(tester);
        expect(ready().onPressed, isNull);
        expect(
          tester
              .widgetList<QariMascot>(find.byType(QariMascot))
              .every((mascot) => mascot.mood == QariMascotMood.sad),
          isTrue,
        );
        expect(tester.takeException(), isNull);
        final sadController = tester
            .widget<LottieBuilder>(find.byType(LottieBuilder))
            .controller!;
        final beforeUncheck = sadController.value;
        await tester.tap(find.text('Qaida is ready'));
        await tester.pump();
        expect(sadController.value, closeTo(beforeUncheck, .001));
        expect(
          tester.widget<QariMascot>(find.byType(QariMascot)).mood,
          QariMascotMood.sad,
        );
        if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
          await pumpChecklist(tester);
          await tester.runAsync(() async {
            final image =
                await (capture.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final dir = Directory(
              Platform.environment['QARI_CHECKLIST_CAPTURE_DIR'] ??
                  '.impeccable/review/checklist-fix',
            )..createSync(recursive: true);
            File(
              '${dir.path}/checklist-unchecked-${width.toInt()}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        debugDisableShadows = true;
      },
    );
  }
  testWidgets(
    'large text stays scrollable and reduced motion removes the pop',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lessonServiceProvider.overrideWithValue(_FiveItems())],
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: LessonPreparationScreen(launch: preview.previewLaunch),
          ),
        ),
      );
      await pumpChecklist(tester);
      await tester.scrollUntilVisible(
        find.text('Wudu completed').hitTestable(),
        100,
      );
      await tester.tap(find.text('Wudu completed'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        tester
            .widgetList<ScaleTransition>(find.byType(ScaleTransition))
            .where((widget) => widget.scale.value > 1),
        isEmpty,
      );
      await tester.scrollUntilVisible(
        find.text('Ready to listen').hitTestable(),
        100,
      );
      expect(tester.takeException(), isNull);
    },
  );
  for (final width in [320.0, 1000.0]) {
    testWidgets('Bismillah stays readable on a $width dp Takhti map', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final capture = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  QaidaItemGrid(
                    items: catalogPracticeItems(1),
                    onItemTap: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await pumpChecklist(tester);
      expect(find.text('Takhti map'), findsNothing);
      final text = tester.widget<Text>(
        find.text('بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ'),
      );
      expect(text.textDirection, TextDirection.rtl);
      expect(text.style?.fontFamily, 'AmiriQuran');
      expect(tester.takeException(), isNull);
      if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
        await tester.runAsync(() async {
          final image =
              await (capture.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory(
            Platform.environment['QARI_CHECKLIST_CAPTURE_DIR'] ??
                '.impeccable/review/checklist-fix',
          )..createSync(recursive: true);
          File(
            '${dir.path}/bismillah-${width.toInt()}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }
}
