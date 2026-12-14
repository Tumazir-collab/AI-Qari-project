import 'helpers/ambient_mascot_motion.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/app/app_navigation.dart';
import 'package:ai_qari_project/features/family/screens/child_profile_form_screen.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/screens/family_dashboard_screen.dart';
import 'package:ai_qari_project/features/lessons/models/child_checklist_item.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/learner_curriculum.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_preparation_state.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_takhti.dart';
import 'package:ai_qari_project/features/lessons/screens/learner_landing_screens.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_preparation_screen.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:ai_qari_project/shared/index.dart';
import '../tool/courtyard_preview.dart' as preview;

void main() {
  useReducedMotionForAmbientMascots();
  setUpAll(() async {
    for (final font in ['Roboto', 'NotoNaskhArabic']) {
      await (FontLoader(
        font,
      )..addFont(rootBundle.load('fonts/$font-Regular.ttf'))).load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  testWidgets('focused footer stays above the keyboard while content scrolls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppScreenScaffold(
          title: 'Learner details',
          footer: AppButton(label: 'Save', onPressed: () {}),
          children: List.generate(16, (n) => ListTile(title: Text('Field $n'))),
        ),
      ),
    );
    final title = tester.getRect(find.text('Learner details'));
    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Learner details')), title);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Save')).bottom, lessThan(440));
    expect(find.text('Save').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('auth agreement keeps visible Material ink feedback', (
    tester,
  ) async {
    var accepted = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AppAuthCard(
            child: CheckboxListTile(
              value: accepted,
              onChanged: (value) => accepted = value!,
              title: const Text('Parent agreement'),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Parent agreement'));
    await tester.pump();
    expect(accepted, isTrue);
    expect(tester.takeException(), isNull);
  });
  test(
    'parent preparation loads settings without starting a session',
    () async {
      final service = _SettingsOnlyLessons();
      final container = ProviderContainer(
        overrides: [lessonServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      final provider = parentLessonPreparationProvider(preview.previewLaunch);
      final sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);
      final state = await container.read(provider.future);
      expect(service.started, 0);
      expect(state.lessonSession, isNull);
      expect(state.child.id, preview.previewChild.id);
      expect(
        await container.read(provider.notifier).completeChecklist([]),
        isFalse,
      );
    },
  );
  testWidgets(
    'setup preserves input after failure and creates once before routine',
    (tester) async {
      final family = _SetupFamily();
      final container = ProviderContainer(
        overrides: [familyDashboardProvider.overrideWith(() => family)],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(familyDashboardProvider, (_, _) {});
      addTearDown(subscription.close);
      await container.read(familyDashboardProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const ChildProfileFormScreen(),
                    ),
                  ),
                  child: const Text('Begin setup'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Begin setup'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).first)
            .textCapitalization,
        TextCapitalization.sentences,
      );
      await tester.enterText(find.byType(TextFormField).first, 'Sara');
      await tester.ensureVisible(find.text('Next: learning preferences'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next: learning preferences'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save and set routine'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save and set routine'));
      await tester.pumpAndSettle();
      expect(family.created, 0);
      expect(
        find.text('Could not save the learner profile. Please try again.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.scrollUntilVisible(
        find.text('Back to learner details'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back to learner details'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        'Sara',
      );
      await tester.ensureVisible(find.text('Next: learning preferences'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next: learning preferences'));
      await tester.pumpAndSettle();
      family.fail = false;
      await tester.scrollUntilVisible(
        find.text('Save and set routine'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save and set routine'));
      await tester.pumpAndSettle();
      expect(family.created, 1);
      expect(
        container.read(appDestinationProvider),
        AppMainDestination.studyPlan,
      );
      expect(
        container
            .read(familyDashboardProvider)
            .requireValue
            .children
            .single
            .displayName,
        'Sara',
      );
      expect(find.byType(ChildProfileFormScreen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('compact journey still exposes every Takhti', (tester) async {
    tester.view.physicalSize = const Size(390, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final curriculum = await preview.PreviewCurriculum().fetch(
      preview.previewChild.id,
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: LearnerJourneyContent(
                curriculum: curriculum,
                onOpen: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Takhti 10'), findsOneWidget);
    await tester.ensureVisible(find.text('Takhti 10'));
    await tester.pumpAndSettle();
    expect(find.text('All Takhti'), findsNothing);
    expect(find.text('Takhti 10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('long learner names and finished curriculum fit a narrow phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const curriculum = LearnerCurriculum(
      currentTakhti: 10,
      takhtis: [
        TakhtiProgress(
          number: 10,
          totalItems: 10,
          masteredItems: 10,
          mastered: true,
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: LearnerJourneyContent(
                curriculum: curriculum,
                onOpen: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mastered'), findsOneWidget);
    expect(find.text('MashaAllah!'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  for (final size in [
    const Size(320, 740),
    const Size(740, 360),
    const Size(1000, 900),
  ]) {
    for (final scale in [1.0, 2.0]) {
      for (final screen in ['parent', 'learn', 'preparation']) {
        testWidgets('$screen fits $size at text scale $scale', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final key = GlobalKey();
          final curriculum = await preview.PreviewCurriculum().fetch(
            preview.previewChild.id,
          );
          final body = screen == 'preparation'
              ? LessonPreparationScreen(launch: preview.previewLaunch)
              : Scaffold(
                  body: SingleChildScrollView(
                    padding: EdgeInsets.zero,
                    child: screen == 'parent'
                        ? ParentHomeContent(
                            state: preview.previewFamily,
                            onAdd: () {},
                            onStart: (_) {},
                            onPlan: (_) {},
                            onProgress: (_) {},
                            onEdit: (_) {},
                          )
                        : LearnerJourneyContent(
                            curriculum: curriculum,
                            onOpen: (_) {},
                          ),
                  ),
                );
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                lessonServiceProvider.overrideWithValue(
                  preview.PreviewLessons(),
                ),
              ],
              child: RepaintBoundary(
                key: key,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.light(),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: body,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (screen == 'preparation') {
            expect(find.text('I’m ready'), findsOneWidget);
            expect(find.byTooltip('Edit checklist item'), findsNothing);
            expect(find.byType(ChoiceChip), findsNothing);
          }
          if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
            await tester.runAsync(() async {
              final image =
                  await (key.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              Directory(
                Platform.environment['QARI_CAPTURE_DIR'] ??
                    '.impeccable/review',
              ).createSync(recursive: true);
              File(
                "${Platform.environment['QARI_CAPTURE_DIR'] ?? '.impeccable/review'}/widget-$screen-${size.width.toInt()}-$scale.png",
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        });
      }
    }
  }
}

class _SettingsOnlyLessons extends LessonService {
  _SettingsOnlyLessons() : super(client: preview.previewClient);
  int started = 0;
  @override
  Future<LessonPreparationState> fetchPreparation(LessonLaunch launch) async {
    started++;
    throw StateError('Parent editing started a session');
  }

  @override
  Future<ChildProfile> fetchChild(String childId) async => preview.previewChild;
  @override
  Future<QaidaTakhti> fetchTakhti(int number) async =>
      QaidaTakhti.fallback(number);
  @override
  Future<List<ChildChecklistItem>> fetchOrSeedChecklistItems(
    String childId,
  ) async => [];
}

class _SetupFamily extends FamilyDashboardViewModel {
  bool fail = true;
  int created = 0;
  @override
  Future<FamilyDashboardState> build() async => FamilyDashboardState(
    settings: FamilySettings.defaults('preview'),
    children: const [],
  );
  @override
  Future<void> addChild(ChildProfileInput input) async {
    if (fail) throw StateError('Simulated save failure');
    created++;
    final child = ChildProfile(
      id: 'saved-child',
      parentId: 'preview',
      displayName: input.displayName,
      learningPace: input.learningPace,
      currentTakhti: input.currentTakhti,
      masteryThreshold: input.masteryThreshold,
      isActive: true,
    );
    state = AsyncData(
      FamilyDashboardState(
        settings: FamilySettings.defaults('preview'),
        children: [child],
        selectedChildId: child.id,
      ),
    );
  }
}
