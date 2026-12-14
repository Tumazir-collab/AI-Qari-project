import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/auth/models/account_access.dart';
import 'package:ai_qari_project/features/auth/services/account_access_service.dart';
import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/learner_curriculum.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_session.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/learner_landing_screens.dart';
import 'package:ai_qari_project/features/lessons/widgets/hold_to_skip_button.dart';
import 'package:ai_qari_project/features/lessons/widgets/model_comparison_cards.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:ai_qari_project/shared/widgets/navigation/parent_access_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _sessionProvider = NotifierProvider<_SessionNotifier, Session?>(
  _SessionNotifier.new,
);

class _SessionNotifier extends Notifier<Session?> {
  @override
  Session? build() => null;
  void select(String? id) => state = id == null
      ? null
      : Session(
          accessToken: 'fixture',
          tokenType: 'bearer',
          user: User(
            id: id,
            appMetadata: const {},
            userMetadata: const {},
            aud: 'authenticated',
            createdAt: '2026-10-14T00:00:00Z',
          ),
        );
}

class _AccessFixture extends AccountAccessService {
  _AccessFixture() : super(client: SupabaseClient('http://localhost', 'test'));
  final requests = <Completer<AccountAccess>>[];
  @override
  Future<AccountAccess> fetch() {
    final pending = Completer<AccountAccess>();
    requests.add(pending);
    return pending.future;
  }
}

Map<String, dynamic> _evidence() => {
  'status': 'ok',
  'verdict': 'different',
  'expected_phonemes': 'بَااء',
  'observed_phonemes': 'تَااء',
  'zipformer': {
    'status': 'ok',
    'verdict': 'different',
    'observed_phonemes': 'ثَااء',
  },
  'decision': {
    'status': 'ok',
    'provider': 'openai_decisions',
    'model': 'gpt-6-luna',
    'rubric': 'qaida-phonetic-match-v1',
    'score': 65,
  },
};

void main() {
  test(
    'role refresh and account switching never reuse a developer grant',
    () async {
      final service = _AccessFixture();
      final container = ProviderContainer(
        overrides: [
          accountAccessServiceProvider.overrideWithValue(service),
          currentAuthSessionProvider.overrideWith(
            (ref) => ref.watch(_sessionProvider),
          ),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(isDeveloperAccountProvider, (_, __) {});
      addTearDown(sub.close);
      final sessions = container.read(_sessionProvider.notifier);
      sessions.select('developer');
      await container.pump();
      expect(container.read(isDeveloperAccountProvider), isFalse);
      service.requests.last.complete(const AccountAccess(isDeveloper: true));
      await container.read(accountAccessProvider.future);
      expect(container.read(isDeveloperAccountProvider), isTrue);
      sessions.select('standard');
      await container.pump();
      expect(container.read(isDeveloperAccountProvider), isFalse);
      service.requests.last.complete(const AccountAccess());
      await container.read(accountAccessProvider.future);
      expect(container.read(isDeveloperAccountProvider), isFalse);
      sessions.select('developer');
      await container.pump();
      service.requests.last.completeError(StateError('Offline'));
      await expectLater(
        container.read(accountAccessProvider.future),
        throwsStateError,
      );
      expect(container.read(isDeveloperAccountProvider), isFalse);
      sessions.select(null);
      await container.pump();
      expect(container.read(isDeveloperAccountProvider), isFalse);
    },
  );

  test(
    'account grants default to standard and every developer word is clickable',
    () {
      expect(AccountAccess.fromJson({}).isDeveloper, isFalse);
      expect(
        AccountAccess.fromJson({'account_type': 'unknown'}).isDeveloper,
        isFalse,
      );
      for (var n = 1; n <= 10; n++) {
        final standard = catalogPracticeItems(n);
        expect(standard.skip(1).every((item) => !item.isClickable), isTrue);
        expect(standard.every((item) => !item.isDevelopmentUnlocked), isTrue);
        expect(
          standard
              .map((item) => item.copyWith(developerUnlocked: true))
              .every((item) => item.isClickable),
          isTrue,
        );
      }
    },
  );

  for (final developer in [false, true]) {
    testWidgets(
      '${developer ? 'developer' : 'standard'} assessment visibility',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: ModelComparisonCards(
                result: _evidence(),
                showComparison: developer,
              ),
            ),
          ),
        );
        expect(find.text('Word'), findsOneWidget);
        expect(find.text('65%'), findsOneWidget);
        expect(find.text('Muaalem'), developer ? findsOneWidget : findsNothing);
        expect(
          find.text('Zipformer'),
          developer ? findsOneWidget : findsNothing,
        );
        expect(find.text('تَااء'), developer ? findsOneWidget : findsNothing);
        expect(find.text('ثَااء'), developer ? findsOneWidget : findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'an exact recognized match shows 100 and uncertainty never invents a score',
    (tester) async {
      Future<void> show(Map<String, dynamic> data) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: ModelComparisonCards(result: data)),
        ),
      );
      final exact = <String, dynamic>{
        'verdict': 'match',
        'expected_phonemes': 'بَااء',
        'observed_phonemes': 'بَااء',
        'differences': [],
      };
      for (final data in [
        exact,
        {...exact, 'status': 'ok'},
      ]) {
        await show(data);
        expect(find.text('100%'), findsOneWidget);
      }
      for (final data in [
        {...exact, 'status': 'unavailable'},
        {...exact, 'status': 'error'},
        {...exact, 'error': 'Recognition failed'},
        {'zipformer': exact},
      ]) {
        await show(data);
        expect(find.text('100%'), findsNothing);
      }
      await show({
        'status': 'ok',
        'verdict': 'uncertain',
        'expected_phonemes': 'بَااء',
      });
      expect(find.text('100%'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is SelectableText && widget.data == 'Not available',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('developer journey unlocks all ten without claiming mastery', (
    tester,
  ) async {
    final curriculum = LearnerCurriculum.fromJson({
      'current_takhti': 1,
      'developer_access': true,
      'takhtis': [
        for (var n = 1; n <= 10; n++)
          {
            'takhti_number': n,
            'total_items': 30,
            'mastered_items': 0,
            'mastered': false,
          },
      ],
    });
    final opened = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: LearnerJourneyContent(
              curriculum: curriculum,
              onOpen: opened.add,
            ),
          ),
        ),
      ),
    );
    final future = find.byKey(const ValueKey('takhti-node-10'));
    await tester.ensureVisible(future);
    await tester.tap(future);
    expect(opened, [10]);
    expect(curriculum.completed, isFalse);
    expect(
      curriculum.takhtis.every((t) => t.isUnlocked(1) && !t.mastered),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  test(
    'skips do not enter mastered counts or hold up the remaining session queue',
    () {
      final session = LessonSession.fromJson({
        'id': 'session',
        'child_id': 'child',
        'study_plan_item_id': 'plan',
        'takhti_number': 1,
        'scheduled_date': '2026-10-14',
        'scheduled_item_ids': ['a', 'b', 'c'],
        'completed_item_ids': [],
        'skipped_item_ids': ['a'],
        'skipped_word_ids': ['a'],
        'current_item_id': 'b',
        'status': 'in_progress',
      });
      expect(session.completedScheduledCount, 0);
      final next = session.completeItem('b');
      expect(next.currentItemId, 'c');
      expect(next.completedScheduledCount, 1);
      expect(next.skippedWordIds, ['a']);
      final complete = next.completeItem('c');
      expect(complete.status, LessonSessionStatus.completed);
      expect(complete.completedScheduledCount, 2);
      expect(complete.skippedItemIds, ['a']);
    },
  );

  Future<void> button(
    WidgetTester tester,
    VoidCallback skip, {
    bool enabled = true,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Center(
          child: HoldToSkipButton(onSkip: skip, enabled: enabled),
        ),
      ),
    ),
  );
  testWidgets('skip needs the full two seconds and runs once for a hold', (
    tester,
  ) async {
    var skips = 0;
    await button(tester, () => skips++);
    final press = await tester.startGesture(
      tester.getCenter(find.byType(HoldToSkipButton)),
    );
    await tester.pump(const Duration(milliseconds: 1999));
    expect(skips, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(skips, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(skips, 1);
    await press.up();
  });
  for (final cancel in [
    'release',
    'move',
    'pointerCancel',
    'background',
    'disable',
    'dispose',
  ]) {
    testWidgets('$cancel cancels a pending skip', (tester) async {
      var skips = 0;
      await button(tester, () => skips++);
      final center = tester.getCenter(find.byType(HoldToSkipButton));
      final press = await tester.startGesture(center);
      await tester.pump(const Duration(seconds: 1));
      switch (cancel) {
        case 'release':
          await press.up();
        case 'move':
          await press.moveTo(center + const Offset(50, 0));
        case 'pointerCancel':
          await press.cancel();
        case 'background':
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
        case 'disable':
          await button(tester, () => skips++, enabled: false);
        case 'dispose':
          await tester.pumpWidget(const SizedBox.shrink());
      }
      await tester.pump(const Duration(seconds: 2));
      expect(skips, 0);
      if (cancel == 'background') {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      }
      if (!['release', 'pointerCancel'].contains(cancel)) await press.up();
      expect(tester.takeException(), isNull);
    });
  }
  for (final covered in [false, true]) {
    testWidgets('skip hold cancels when ${covered ? 'covered' : 'hidden'}', (
      tester,
    ) async {
      var skips = 0;
      final navigator = GlobalKey<NavigatorState>();
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (_, active, child) =>
                TickerMode(enabled: active, child: child!),
            child: Scaffold(body: HoldToSkipButton(onSkip: () => skips++)),
          ),
        ),
      );
      final skip = find.byType(HoldToSkipButton);
      final gesture = await tester.startGesture(tester.getCenter(skip));
      await tester.pump(const Duration(seconds: 1));
      if (covered) {
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const Scaffold()),
        );
      } else {
        visible.value = false;
      }
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await gesture.up();
      expect(skips, 0);
      if (covered) {
        navigator.currentState!.pop();
      } else {
        visible.value = true;
      }
      await tester.pumpAndSettle();
      final fresh = await tester.startGesture(tester.getCenter(skip));
      await tester.pump(const Duration(seconds: 2));
      await fresh.up();
      expect(skips, 1);
    });
  }

  testWidgets('keyboard skip has a cancelable accessible confirmation', (
    tester,
  ) async {
    var skips = 0;
    await button(tester, () => skips++);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Skip this word?'), findsOneWidget);
    await tester.tap(find.text('Keep practising'));
    await tester.pumpAndSettle();
    expect(skips, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip word'));
    await tester.pumpAndSettle();
    expect(skips, 1);
  });

  testWidgets(
    'skipped word stays clickable and red, then clears to normal green',
    (tester) async {
      final word = catalogPracticeItems(
        1,
      ).first.copyWith(status: QaidaPracticeItemStatus.skipped);
      expect(word.isClickable, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SizedBox(
              width: 160,
              height: 180,
              child: QaidaItemTile(item: word),
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);
      final ink = tester.widget<Ink>(find.byType(Ink).first);
      expect((ink.decoration as BoxDecoration).color, AppColors.errorContainer);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SizedBox(
              width: 160,
              height: 180,
              child: QaidaItemTile(
                item: word.copyWith(status: QaidaPracticeItemStatus.completed),
              ),
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.skip_next_rounded), findsNothing);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      final cleared = tester.widget<Ink>(find.byType(Ink).first);
      expect(
        (cleared.decoration as BoxDecoration).color,
        AppColors.successContainer,
      );
    },
  );

  if (Platform.environment['QARI_CAPTURE_ACCOUNT_SKIP'] == '1') {
    testWidgets(
      'capture account and skip surfaces on phone tablet and large text',
      (tester) async {
        for (final font in ['Roboto', 'NotoNaskhArabic', 'MaterialIcons']) {
          final path = font == 'MaterialIcons'
              ? 'fonts/MaterialIcons-Regular.otf'
              : 'fonts/$font-Regular.ttf';
          await (FontLoader(font)..addFont(rootBundle.load(path))).load();
        }
        final key = GlobalKey();
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        for (final (width, height, scale) in [
          (390.0, 844.0, 1.0),
          (800.0, 1100.0, 1.0),
          (390.0, 844.0, 2.0),
        ]) {
          tester.view.physicalSize = Size(width, height);
          for (final developer in [false, true]) {
            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.light(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: RepaintBoundary(
                  key: key,
                  child: Scaffold(
                    appBar: AppBar(
                      title: const Text('Practise Baa'),
                      actions: [
                        HoldToSkipButton(onSkip: () {}),
                        ParentAccessButton(onAuthorized: () {}),
                      ],
                    ),
                    body: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          ModelComparisonCards(
                            result: _evidence(),
                            showComparison: developer,
                            completionEnabled: true,
                          ),
                          const SizedBox(height: 24),
                          const Text('Skipped word · tap to retry'),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: 160,
                            height: 180,
                            child: QaidaItemTile(
                              item: catalogPracticeItems(1).first.copyWith(
                                status: QaidaPracticeItemStatus.skipped,
                              ),
                              onTap: () {},
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await tester.runAsync(() async {
              final picture =
                  await (key.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImage();
              final png = await picture.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final folder = Directory('build/account-word-skip/ui')
                ..createSync(recursive: true);
              File(
                '${folder.path}/${developer ? 'developer' : 'standard'}-${width.toInt()}-$scale.png',
              ).writeAsBytesSync(png!.buffer.asUint8List());
              picture.dispose();
            });
          }
        }
      },
    );
  }
}
