import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_routes.dart';
import 'package:ai_qari_project/app/app_navigation.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/auth/screens/login_screen.dart';
import 'package:ai_qari_project/features/auth/screens/reset_password_screen.dart';
import 'package:ai_qari_project/features/auth/screens/signup_screen.dart';
import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'package:ai_qari_project/features/auth/widgets/auth_footer_switch.dart';
import 'package:ai_qari_project/features/family/screens/family_settings_screen.dart';
import 'package:ai_qari_project/features/family/screens/audio_privacy_screen.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/qari_guide.dart';
import 'package:ai_qari_project/features/lessons/screens/today_lesson_completed_screen.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../tool/courtyard_preview.dart' as preview;
import 'helpers/ambient_mascot_motion.dart';

void _expectCompleteLabel(WidgetTester tester, String label) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: find.widgetWithText(AppButton, label),
      matching: find.text(label),
    ),
  );
  expect(paragraph.didExceedMaxLines, isFalse, reason: label);
  for (final word in label.split(' ')) {
    final start = label.indexOf(word);
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + word.length),
    );
    expect(boxes, hasLength(1), reason: '$word must stay intact in $label');
    expect(boxes.single.left, greaterThanOrEqualTo(-0.01));
    expect(boxes.single.right, lessThanOrEqualTo(paragraph.size.width + 0.01));
    expect(
      boxes.single.bottom,
      lessThanOrEqualTo(paragraph.size.height + 0.01),
    );
  }
}

void main() {
  useReducedMotionForAmbientMascots();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://button-layout.example',
      anonKey: 'test-key',
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
      httpClient: MockClient(
        (request) async => http.Response(
          '{"revision":1,"reference_matching":false,"model_training":false}',
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    await (FontLoader('Roboto')
          ..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))
          ..addFont(rootBundle.load('fonts/Roboto-Bold.ttf')))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader(
      'Merienda',
    )..addFont(rootBundle.load('fonts/Merienda.ttf'))).load();
  });
  tearDownAll(() => Supabase.instance.dispose());

  testWidgets(
    'completion actions retain retry and learning navigation at narrow 2x text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            familyDashboardProvider.overrideWith(preview.PreviewDashboard.new),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Consumer(
              builder: (context, ref, _) {
                ref.watch(familyDashboardProvider);
                return Scaffold(
                  body: AppButton(
                    label: 'Open completion',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TodayLessonCompletedScreen(
                          launch: TodayLessonCompletedLaunch(
                            lessonLaunch: preview.previewLaunch,
                            childName: 'Amina',
                            qariGuide: QariGuide.tumazir,
                            completedScheduledItems: 3,
                            totalScheduledItems: 3,
                            retryCount: 0,
                            todayItemIds: const [],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open completion'));
      await tester.pumpAndSettle();
      expect(find.text('Practice again').hitTestable(), findsOneWidget);
      expect(find.text('Back to learning').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Practice again'));
      await tester.pumpAndSettle();
      expect(find.text('Open completion').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Open completion'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back to learning'));
      await tester.pumpAndSettle();
      expect(find.text('Open completion').hitTestable(), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.text('Open completion')),
      );
      expect(container.read(appDestinationProvider), AppMainDestination.learn);
      expect(
        container.read(familyDashboardProvider).requireValue.selectedChildId,
        preview.previewChild.id,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 360.0, 1024.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'stacked peer actions share their tallest label height at $width with $scale text',
        (tester) async {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          const longLabel = 'Continue learning and finish revision';
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              home: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: CustomScrollView(
                    slivers: [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.all(
                            AppSpacing.screenPadding,
                          ),
                          child: Column(
                            children: [
                              AppButtonGroup(
                                axis: Axis.vertical,
                                children: [
                                  AppButton(
                                    label: longLabel,
                                    onPressed: () {},
                                    iconData: Icons.arrow_forward,
                                  ),
                                  AppButton(
                                    label: 'Back',
                                    onPressed: null,
                                    variant: AppButtonVariant.outlined,
                                  ),
                                ],
                              ),
                              const Spacer(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final first = tester.getSize(
            find.widgetWithText(AppButton, longLabel),
          );
          final second = tester.getSize(find.widgetWithText(AppButton, 'Back'));
          expect(first.width, closeTo(second.width, 0.01));
          expect(first.height, closeTo(second.height, 0.01));
          _expectCompleteLabel(tester, longLabel);
          _expectCompleteLabel(tester, 'Back');
          expect(tester.takeException(), isNull);
        },
      );
      for (final screen in [
        (
          name: 'login',
          page: const LoginScreen(),
          labels: ['Sign in', 'Create account'],
        ),
        (
          name: 'signup',
          page: const SignupScreen(),
          labels: ['Create account', 'Sign in'],
        ),
        (
          name: 'reset',
          page: const ResetPasswordScreen(),
          labels: ['Update password'],
        ),
        (
          name: 'settings',
          page: const FamilySettingsScreen(),
          labels: <String>[],
        ),
        (
          name: 'profile',
          page: const ParentAccountScreen(),
          labels: ['Save name', 'Sign out'],
        ),
        (
          name: 'learners',
          page: const LearnerSettingsScreen(),
          labels: ['Add a learner'],
        ),
        (
          name: 'defaults',
          page: LearningDefaultsScreen(
            settings: preview.previewFamily.settings,
          ),
          labels: ['Save defaults'],
        ),
        (
          name: 'privacy',
          page: const AudioPrivacyScreen(
            childId: 'test-child',
            learnerName: 'Amina',
          ),
          labels: ['Save choices', 'Reload choices'],
        ),
        (
          name: 'completion',
          page: TodayLessonCompletedScreen(
            launch: TodayLessonCompletedLaunch(
              lessonLaunch: preview.previewLaunch,
              childName: 'Amina',
              qariGuide: QariGuide.tumazir,
              completedScheduledItems: 3,
              totalScheduledItems: 3,
              retryCount: 0,
              todayItemIds: const [],
            ),
          ),
          labels: ['Back to learning', 'Practice again'],
        ),
      ]) {
        testWidgets('${screen.name} actions fit at $width with $scale text', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final boundary = GlobalKey();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                familyDashboardProvider.overrideWith(
                  preview.PreviewDashboard.new,
                ),
                currentUserEmailProvider.overrideWithValue(
                  'parent@example.com',
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.light(),
                home: RepaintBoundary(key: boundary, child: screen.page),
                routes: {
                  AppRoutes.signup: (_) =>
                      const Scaffold(body: Text('Signup destination')),
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (screen.name == 'privacy') {
            expect(find.textContaining('Could not load'), findsNothing);
          }
          final widths = <double>[];
          final heights = <double>[];
          for (final label in screen.labels) {
            final action = find.widgetWithText(AppButton, label);
            if (action.evaluate().isEmpty) {
              await tester.scrollUntilVisible(
                find.text(label),
                300,
                scrollable: find.byType(Scrollable).first,
              );
            }
            await tester.ensureVisible(action);
            await tester.pumpAndSettle();
            _expectCompleteLabel(tester, label);
            final size = tester.getSize(action);
            if (screen.name == 'privacy') {
              expect(tester.widget<AppButton>(action).onPressed, isNotNull);
            }
            widths.add(size.width);
            heights.add(size.height);
            expect(
              size.height,
              greaterThanOrEqualTo(AppButtonSize.standard.height),
            );
          }
          if (screen.name == 'login' || screen.name == 'signup') {
            await tester.ensureVisible(find.byType(AuthFooterSwitch));
            await tester.pumpAndSettle();
          }
          for (final buttonWidth in widths.skip(1)) {
            expect(buttonWidth, closeTo(widths.first, 0.01));
          }
          if (screen.name == 'login' ||
              screen.name == 'signup' ||
              screen.name == 'privacy' ||
              screen.name == 'completion') {
            expect(heights[0], closeTo(heights[1], 0.01));
          }
          if (screen.name == 'login') {
            await tester.tap(find.text('Create account'));
            await tester.pumpAndSettle();
            expect(find.text('Signup destination'), findsOneWidget);
            Navigator.of(tester.element(find.text('Signup destination'))).pop();
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
          if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
            await tester.runAsync(() async {
              final image =
                  await (boundary.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final directory = Directory(
                '.impeccable/review/explore-v10040/remaining-buttons',
              )..createSync(recursive: true);
              File(
                '${directory.path}/${screen.name}-${width.toInt()}-$scale.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        });
      }
    }
  }
}
