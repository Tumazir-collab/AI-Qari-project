import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void expectWholeWord(WidgetTester tester, String label, String word) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
  final start = label.indexOf(word);
  expect(
    paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + word.length),
    ),
    hasLength(1),
    reason: '$word must stay on one line',
  );
}

void main() {
  setUpAll(() async {
    await (FontLoader('Roboto')
          ..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))
          ..addFont(rootBundle.load('fonts/Roboto-Bold.ttf')))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  for (final variant in AppButtonVariant.values) {
    testWidgets('narrow $variant icon button wraps between complete words', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 132,
                child: AppButton(
                  label: 'Continue learning',
                  iconData: Icons.arrow_forward,
                  variant: variant,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectWholeWord(tester, 'Continue learning', 'Continue');
      expectWholeWord(tester, 'Continue learning', 'learning');
      expect(tester.takeException(), isNull);
      expect(
        tester
            .getSize(find.widgetWithText(AppButton, 'Continue learning'))
            .height,
        greaterThanOrEqualTo(48),
      );
    });
  }

  for (final layout in [
    (name: 'phone', size: const Size(390, 844), scale: 1.0),
    (name: 'narrow-2x', size: const Size(320, 740), scale: 2.0),
    (name: 'landscape', size: const Size(844, 390), scale: 1.0),
    (name: 'tablet', size: const Size(1024, 1366), scale: 1.0),
  ]) {
    testWidgets('related actions match bounds on ${layout.name}', (
      tester,
    ) async {
      tester.view.physicalSize = layout.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var finished = false;
      final boundary = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(layout.scale)),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(18),
                child: LayoutBuilder(
                  builder: (context, bounds) => RepaintBoundary(
                    key: boundary,
                    child: ColoredBox(
                      color: AppColors.appBackground,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: AppButtonGroup(
                          axis: bounds.maxWidth < 300 * layout.scale
                              ? Axis.vertical
                              : Axis.horizontal,
                          children: [
                            const AppButton(
                              label: 'Back',
                              iconData: Icons.chevron_left_rounded,
                              variant: AppButtonVariant.outlined,
                              onPressed: null,
                            ),
                            AppButton(
                              label: 'Finish revision',
                              iconData: Icons.check_circle_outline_rounded,
                              onPressed: () => finished = true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final back = tester.getRect(find.widgetWithText(AppButton, 'Back'));
      final finish = tester.getRect(
        find.widgetWithText(AppButton, 'Finish revision'),
      );
      expect(back.width, closeTo(finish.width, 0.01));
      expect(back.height, greaterThanOrEqualTo(48));
      expect(finish.height, greaterThanOrEqualTo(48));
      if (layout.scale == 1) {
        expect(back.top, finish.top);
        expect(back.height, finish.height);
      } else {
        expect(back.left, finish.left);
        expect(back.width, layout.size.width - 36);
        expect(back.bottom, lessThan(finish.top));
      }
      expectWholeWord(tester, 'Finish revision', 'Finish');
      expectWholeWord(tester, 'Finish revision', 'revision');
      if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory('.impeccable/review/explore-v10038');
          dir.createSync(recursive: true);
          File(
            '${dir.path}/related-actions-${layout.name}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.text('Finish revision'));
      await tester.pumpAndSettle();
      expect(finished, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('button groups support intrinsic-height sliver layouts', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  children: [
                    AppButtonGroup(
                      children: [
                        AppButton(label: 'Back', onPressed: () {}),
                        AppButton(label: 'Next', onPressed: () {}),
                      ],
                    ),
                    const Spacer(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 360.0, 390.0, 1000.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('page controls keep words intact at $width and $scale text', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var page = 0;
        final boundary = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: const SizedBox(),
                bottomNavigationBar: Padding(
                  padding: const EdgeInsets.all(18),
                  child: StatefulBuilder(
                    builder: (context, setState) => RepaintBoundary(
                      key: boundary,
                      child: TakhtiPageNavigation(
                        activePageIndex: page,
                        pageCount: 3,
                        onPageChanged: (value) => setState(() => page = value),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expectWholeWord(tester, 'Previous', 'Previous');
        expectWholeWord(tester, 'Next', 'Next');
        final previous = tester.getRect(
          find.widgetWithText(AppButton, 'Previous'),
        );
        final next = tester.getRect(find.widgetWithText(AppButton, 'Next'));
        expect(previous.width, closeTo(next.width, 0.01));
        if ((previous.top - next.top).abs() < 0.01) {
          expect(previous.height, next.height);
        } else {
          expect(previous.left, next.left);
        }
        if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final dir = Directory('.impeccable/review/compact-buttons');
            dir.createSync(recursive: true);
            File(
              '${dir.path}/footer-${width.toInt()}-$scale.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        expect(
          tester
              .widget<AppButton>(find.widgetWithText(AppButton, 'Previous'))
              .onPressed,
          isNull,
        );
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
        }
        expect(find.text('Page 3 of 3'), findsOneWidget);
        expect(
          tester
              .widget<AppButton>(find.widgetWithText(AppButton, 'Next'))
              .onPressed,
          isNull,
        );
        await tester.tap(find.text('Previous'));
        await tester.pumpAndSettle();
        expect(find.text('Page 2 of 3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
