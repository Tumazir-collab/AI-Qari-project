import 'dart:async';
import 'dart:io';

import 'package:ai_qari_project/app/app_routes.dart';
import 'package:ai_qari_project/features/auth/services/auth_service.dart';
import 'package:ai_qari_project/features/auth/utils/auth_validators.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/family/models/study_routine.dart';
import 'package:ai_qari_project/features/family/services/study_planner_service.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_one_items.dart';
import 'package:ai_qari_project/features/lessons/models/child_checklist_item.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_preparation_state.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_progress.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_session.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_assessment_launch.dart';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_lesson_item.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_takhti.dart';
import 'package:ai_qari_project/features/lessons/models/qari_guide.dart';
import 'package:ai_qari_project/features/lessons/models/study_session_checklist.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_guide_service.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('Auth validation', () {
    test('validateEmail enforces a valid email format', () {
      expect(validateEmail(''), equals('Please enter your email.'));
      expect(
        validateEmail('not-an-email'),
        equals('Enter a valid email address.'),
      );
      expect(validateEmail('parent@example.com'), isNull);
    });

    test('validatePassword requires minimum length', () {
      expect(validatePassword(''), equals('Please enter your password.'));
      expect(
        validatePassword('12345'),
        equals('Password must be at least 6 characters.'),
      );
      expect(validatePassword('123456'), isNull);
    });

    test('validateParentName requires at least two characters', () {
      expect(validateParentName(''), equals('Please enter the parent name.'));
      expect(
        validateParentName('A'),
        equals('Name must be at least 2 characters.'),
      );
      expect(validateParentName('Ali'), isNull);
    });
  });

  group('Auth error mapping', () {
    test('maps timeout exceptions', () {
      final message = AuthService.mapAuthError(
        TimeoutException('timeout'),
        'sign_in',
      );
      expect(message, equals('The request timed out. Please try again.'));
    });

    test('maps socket exceptions', () {
      final message = AuthService.mapAuthError(
        const SocketException('host lookup failed'),
        'sign_in',
      );
      expect(message, equals('Please check your internet connection.'));
    });

    test('maps Supabase retryable fetch failures as connection issues', () {
      final message = AuthService.mapAuthError(
        AuthRetryableFetchException(message: 'Failed host lookup'),
        'sign_up',
      );
      expect(
        message,
        equals('Please check your internet connection or Supabase setup.'),
      );
    });

    test('maps unknown issues safely', () {
      final message = AuthService.mapAuthError(
        Exception('network timeout'),
        'sign_in',
      );
      expect(message, equals('Something went wrong. Please try again.'));
    });
  });

  group('Family models', () {
    test('family settings defaults match Module 1 planning constraints', () {
      final settings = FamilySettings.defaults('parent-1');

      expect(settings.studyDaysPerWeek, 5);
      expect(settings.sessionMinutes, 30);
      expect(settings.repetitionsPerLetter, 5);
    });

    test('child input serializes to parent-owned Supabase columns', () {
      const input = ChildProfileInput(
        displayName: 'Ahmed',
        birthYear: 2018,
        learningPace: LearningPace.standard,
        currentTakhti: 2,
        masteryThreshold: 80,
      );

      expect(input.toInsertJson('parent-1'), {
        'parent_id': 'parent-1',
        'display_name': 'Ahmed',
        'birth_year': 2018,
        'learning_pace': 'standard',
        'current_takhti': 2,
        'mastery_threshold': 80,
        'qari_guide_id': QariGuide.defaultId,
        'is_active': true,
      });
    });

    test('child profile stores qari guide preference with safe fallback', () {
      final child = ChildProfile.fromJson({
        'id': 'child-1',
        'parent_id': 'parent-1',
        'display_name': 'Ahmed',
        'learning_pace': 'standard',
        'current_takhti': 2,
        'mastery_threshold': 80,
        'is_active': true,
        'qari_guide_id': 'qari_guide_blue',
      });
      final fallback = ChildProfile.fromJson({
        'id': 'child-2',
        'parent_id': 'parent-1',
        'display_name': 'Sara',
        'learning_pace': 'relaxed',
        'qari_guide_id': 'unknown',
      });
      const input = ChildProfileInput(
        displayName: 'Ahmed',
        learningPace: LearningPace.standard,
        currentTakhti: 1,
        masteryThreshold: 80,
        qariGuideId: 'qari_guide_gold',
      );

      expect(child.qariGuideId, QariGuide.defaultId);
      expect(fallback.qariGuideId, QariGuide.defaultId);
      expect(input.toUpdateJson()['qari_guide_id'], QariGuide.defaultId);
    });

    test(
      'study routine input normalizes selected days',
      () {
        const input = StudyRoutineInput(
          childId: 'child-1',
          studyDays: [5, 1, 5, 8, 3],
          sessionTime: '17:30:00',
          sessionMinutes: 30,
          reminderMinutesBefore: 60,
        );

        expect(input.normalizedStudyDays, [1, 3, 5]);
      },
    );

    test('planner preserves legitimate repeated final Takhti sessions', () {
      final visibleItems = StudyPlannerService.visiblePlanItems([
        _planItem(
          id: 'takhti-9',
          childId: 'child-1',
          takhtiNumber: 9,
          lessonDate: DateTime(2026, 8, 27),
          status: StudyPlanItemStatus.scheduled,
        ),
        _planItem(
          id: 'takhti-10-first',
          childId: 'child-1',
          takhtiNumber: 10,
          lessonDate: DateTime(2026, 8, 28),
          status: StudyPlanItemStatus.scheduled,
        ),
        _planItem(
          id: 'takhti-10-duplicate',
          childId: 'child-1',
          takhtiNumber: 10,
          lessonDate: DateTime(2026, 8, 31),
          status: StudyPlanItemStatus.scheduled,
        ),
      ]);

      expect(visibleItems.map((item) => item.id), [
        'takhti-9',
        'takhti-10-first',
        'takhti-10-duplicate',
      ]);
    });

    test('lesson launch maps dashboard next lesson into preparation flow', () {
      final item = _planItem(
        id: 'next',
        childId: 'child-1',
        takhtiNumber: 3,
        lessonDate: DateTime(2026, 6, 30),
        status: StudyPlanItemStatus.scheduled,
      );

      final launch = LessonLaunch.fromPlanItem(item);

      expect(launch.childId, 'child-1');
      expect(launch.studyPlanItemId, 'next');
      expect(launch.takhtiNumber, 3);
      expect(launch.lessonDate, DateTime(2026, 6, 30));
      expect(launch.status, StudyPlanItemStatus.scheduled);
      expect(launch.isLocked, isFalse);
    });

    test('app routes expose focused practice and assessment routes', () {
      expect(AppRoutes.focusedPractice, '/lessons/focused-practice');
      expect(AppRoutes.takhtiCompletion, '/lessons/takhti-completion');
      expect(AppRoutes.todayLessonCompleted, '/lessons/today-completed');
      expect(AppRoutes.lessonAssessment, '/lessons/assessment');
    });
  });

  group('Lesson preparation models', () {
    test('qari guide lookup defaults and resolves valid options', () {
      expect(QariGuide.byId(null), QariGuide.tumazir);
      expect(QariGuide.byId('missing'), QariGuide.tumazir);
      expect(QariGuide.byId('qari_guide_gold'), QariGuide.tumazir);
      expect(QariGuide.values, hasLength(1));
      expect(QariGuide.tumazir.name, 'Qaria Tumazir');
    });

    test('lesson guide prompts include child name and selected guide', () {
      final prompts = const LessonGuideService().promptsFor(
        childName: 'Ahmed',
        learningPace: LearningPace.standard,
        guide: QariGuide.tumazir,
        itemIndex: 1,
        totalItems: 3,
      );

      expect(prompts.greeting, contains('Ahmed'));
      expect(prompts.greeting, contains(QariGuide.tumazir.name));
      expect(prompts.listenRead, contains('listen to your parent'));
      expect(prompts.parentCheck, contains('Parent check'));
    });

    test('lesson guide repeat prompts respond to learning pace', () {
      final relaxed = const LessonGuideService().promptsFor(
        childName: 'Ahmed',
        learningPace: LearningPace.relaxed,
        guide: QariGuide.tumazir,
        itemIndex: 1,
        totalItems: 3,
      );
      final standard = const LessonGuideService().promptsFor(
        childName: 'Ahmed',
        learningPace: LearningPace.standard,
        guide: QariGuide.tumazir,
        itemIndex: 1,
        totalItems: 3,
      );
      final accelerated = const LessonGuideService().promptsFor(
        childName: 'Ahmed',
        learningPace: LearningPace.accelerated,
        guide: QariGuide.tumazir,
        itemIndex: 1,
        totalItems: 3,
      );

      expect(relaxed.repeat, contains('slowly two times'));
      expect(standard.repeat, contains('three times'));
      expect(accelerated.repeat, contains('smooth reading'));
      expect({
        relaxed.repeat,
        standard.repeat,
        accelerated.repeat,
      }, hasLength(3));
    });

    test('module 4 guide prompts avoid later-module feature claims', () {
      final text = const LessonGuideService()
          .promptsFor(
            childName: 'Ahmed',
            learningPace: LearningPace.standard,
            guide: QariGuide.tumazir,
            itemIndex: 1,
            totalItems: 3,
          )
          .joinedForTests()
          .toLowerCase();

      expect(text, isNot(contains('record')));
      expect(text, isNot(contains('pronunciation')));
      expect(text, isNot(contains('audio')));
      expect(text, isNot(contains('reward')));
    });

    test('qaida takhti parses Supabase lesson catalog rows', () {
      final takhti = QaidaTakhti.fromJson({
        'takhti_number': 3,
        'title': 'Takhti 3 - Short vowels',
        'description': 'Practice zabar, zer, and pesh sounds.',
        'sort_order': 3,
        'is_active': true,
      });

      expect(takhti.takhtiNumber, 3);
      expect(takhti.title, 'Takhti 3 - Short vowels');
      expect(takhti.isActive, isTrue);
    });

    test('qaida lesson item keeps item type and display fields', () {
      final item = QaidaLessonItem.fromJson({
        'id': 'lesson-item-1',
        'takhti_number': 1,
        'item_order': 2,
        'item_type': 'letters',
        'arabic_text': 'ا ب ت ث',
        'transliteration': 'alif, baa, taa, thaa',
        'instruction': 'Read each letter separately.',
        'hint_text': 'Keep the sound short.',
        'is_active': true,
      });

      expect(item.itemType, QaidaLessonItemType.letters);
      expect(item.itemOrder, 2);
      expect(item.arabicText, 'ا ب ت ث');
      expect(item.transliteration, contains('alif'));
    });

    test('takhti 1 structured content contains only 30 isolated Huruf', () {
      final arabicItems = takhtiOneItems.map((item) => item.arabic).toList();

      expect(takhtiOneItems, hasLength(30));
      expect(arabicItems.first, 'ا');
      expect(arabicItems[arabicItems.indexOf('م') + 1], 'ن');
      expect(arabicItems[arabicItems.indexOf('ن') + 1], 'و');
      expect(arabicItems[arabicItems.indexOf('و') + 1], 'ه');
      expect(arabicItems[arabicItems.indexOf('ه') + 1], 'ء');
      expect(arabicItems[arabicItems.indexOf('ء') + 1], 'ي');
      expect(arabicItems.last, 'ے');
      expect(arabicItems.toSet(), hasLength(30));
      expect(
        takhtiOneItems.map((item) => item.order),
        List<int>.generate(30, (index) => index + 1),
      );
      expect(takhtiOneItems.map((item) => item.itemType).toSet(), {
        QaidaLessonItemType.letters,
      });

      const forbiddenArabicFragments = [
        'َ',
        'ِ',
        'ُ',
        'ً',
        'ٍ',
        'ٌ',
        'ْ',
        'ّ',
        'بَ',
        'بِ',
        'بُ',
        'بَا',
        'بُو',
        'بِي',
      ];
      for (final item in takhtiOneItems) {
        expect(item.arabic.trim().split(RegExp(r'\s+')), hasLength(1));
        expect(item.arabic.runes, hasLength(1));
        for (final forbidden in forbiddenArabicFragments) {
          expect(item.arabic, isNot(contains(forbidden)));
        }
        expect(item.name.toLowerCase(), isNot(contains('through')));
        expect(item.name.toLowerCase(), isNot(contains('revision')));
      }
    });

    test(
      'takhti 1 lesson items are loaded from structured isolated letters',
      () {
        final lessonItems = takhtiOneLessonItems();
        final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
          items: lessonItems,
          currentIndex: 0,
        );

        expect(lessonItems, hasLength(30));
        expect(lessonItems.map((item) => item.itemType).toSet(), {
          QaidaLessonItemType.letters,
        });
        expect(practiceItems.map((item) => item.arabicText).toList(), [
          'ا',
          'ب',
          'ت',
          'ث',
          'ج',
          'ح',
          'خ',
          'د',
          'ذ',
          'ر',
          'ز',
          'س',
          'ش',
          'ص',
          'ض',
          'ط',
          'ظ',
          'ع',
          'غ',
          'ف',
          'ق',
          'ك',
          'ل',
          'م',
          'ن',
          'و',
          'ه',
          'ء',
          'ي',
          'ے',
        ]);
        expect(practiceItems.map((item) => item.transliteration).toList(), [
          'alif',
          'baa',
          'taa',
          'thaa',
          'jeem',
          'haa',
          'khaa',
          'daal',
          'dhaal',
          'raa',
          'zaa',
          'seen',
          'sheen',
          'saad',
          'daad',
          'taa',
          'zaa',
          'ain',
          'ghain',
          'faa',
          'qaaf',
          'kaaf',
          'laam',
          'meem',
          'noon',
          'waaw',
          'haa',
          'hamza',
          'yaa',
          'bari yaa',
        ]);
      },
    );

    test(
      'qaida practice items expose locked current and completed statuses',
      () {
        final lessonItem = QaidaLessonItem(
          id: 'lesson-1',
          takhtiNumber: 1,
          itemOrder: 1,
          itemType: QaidaLessonItemType.revision,
          arabicText: 'ا ب ت',
          transliteration: 'Alif Baa Taa',
          isActive: true,
        );

        final items = QaidaPracticeItem.fromLessonItem(
          item: lessonItem,
          currentIndex: 1,
        );

        expect(items[0].status, QaidaPracticeItemStatus.completed);
        expect(items[0].isClickable, isTrue);
        expect(items[1].status, QaidaPracticeItemStatus.current);
        expect(items[1].isClickable, isTrue);
        expect(items[2].status, QaidaPracticeItemStatus.locked);
        expect(items[2].isClickable, isFalse);
      },
    );

    test('qaida practice items expose scheduled next daily queue state', () {
      final lessonItem = QaidaLessonItem(
        id: 'lesson-1',
        takhtiNumber: 1,
        itemOrder: 1,
        itemType: QaidaLessonItemType.revision,
        arabicText: 'بَ بِ بُ',
        transliteration: 'ba bi bu',
        isActive: true,
      );

      final items = QaidaPracticeItem.fromLessonItem(
        item: lessonItem,
        currentIndex: 1,
        scheduledItemIds: const ['lesson-1-1', 'lesson-1-2'],
        completedItemIds: const ['lesson-1-0'],
        currentItemId: 'lesson-1-1',
      );

      expect(items[0].status, QaidaPracticeItemStatus.completed);
      expect(items[0].isClickable, isTrue);
      expect(items[1].status, QaidaPracticeItemStatus.current);
      expect(items[1].isClickable, isTrue);
      expect(items[2].status, QaidaPracticeItemStatus.scheduledNext);
      expect(items[2].isClickable, isFalse);
    });

    test('lesson session queue size follows learning pace and duration', () {
      expect(
        LessonSession.queueSizeFor(
          learningPace: LearningPace.relaxed,
          sessionMinutes: 30,
        ),
        1,
      );
      expect(
        LessonSession.queueSizeFor(
          learningPace: LearningPace.standard,
          sessionMinutes: 30,
        ),
        2,
      );
      expect(
        LessonSession.queueSizeFor(
          learningPace: LearningPace.accelerated,
          sessionMinutes: 45,
        ),
        4,
      );
    });

    test('lesson session ignores completion outside current queue item', () {
      final session = LessonSession(
        id: 'session-1',
        childId: 'child-1',
        studyPlanItemId: 'plan-1',
        takhtiNumber: 1,
        scheduledDate: DateTime(2026, 7, 5),
        scheduledItemIds: const ['item-1', 'item-2'],
        completedItemIds: const [],
        currentItemId: 'item-1',
        status: LessonSessionStatus.inProgress,
      );

      final updated = session.completeItem('item-2');

      expect(updated.completedItemIds, isEmpty);
      expect(updated.currentItemId, 'item-1');
      expect(updated.status, LessonSessionStatus.inProgress);
    });

    test('lesson session completion is idempotent for completed items', () {
      final session = LessonSession(
        id: 'session-1',
        childId: 'child-1',
        studyPlanItemId: 'plan-1',
        takhtiNumber: 1,
        scheduledDate: DateTime(2026, 7, 5),
        scheduledItemIds: const ['item-1', 'item-2'],
        completedItemIds: const ['item-1'],
        currentItemId: 'item-2',
        status: LessonSessionStatus.inProgress,
      );

      final updated = session.completeItem('item-1');

      expect(updated.completedItemIds, ['item-1']);
      expect(updated.currentItemId, 'item-2');
      expect(updated.status, LessonSessionStatus.inProgress);
    });

    test('takhti overview flattens all lesson rows into one item map', () {
      final rows = [
        QaidaLessonItem(
          id: 'row-1',
          takhtiNumber: 1,
          itemOrder: 1,
          itemType: QaidaLessonItemType.revision,
          arabicText: 'ا ب',
          transliteration: 'Alif Baa',
          isActive: true,
        ),
        QaidaLessonItem(
          id: 'row-2',
          takhtiNumber: 1,
          itemOrder: 2,
          itemType: QaidaLessonItemType.revision,
          arabicText: 'ت ث',
          transliteration: 'Taa Saa',
          isActive: true,
        ),
      ];

      final items = QaidaPracticeItem.fromTakhtiLessonItems(
        items: rows,
        currentIndex: 1,
      );

      expect(items.map((item) => item.arabicText), ['ا', 'ب', 'ت', 'ث']);
      expect(items.map((item) => item.orderIndex), [0, 1, 2, 3]);
      expect(items[0].status, QaidaPracticeItemStatus.completed);
      expect(items[1].status, QaidaPracticeItemStatus.current);
      expect(items[2].status, QaidaPracticeItemStatus.locked);
      expect(items[3].status, QaidaPracticeItemStatus.locked);
    });

    test('final Takhti overview maps revision letters to sample labels', () {
      final rows = [
        QaidaLessonItem(
          id: 'takhti-10-row-1',
          takhtiNumber: 10,
          itemOrder: 1,
          itemType: QaidaLessonItemType.revision,
          arabicText: 'ا ب ت ث ج ح خ',
          transliteration: 'alif through khaa',
          isActive: true,
        ),
      ];

      final items = QaidaPracticeItem.fromTakhtiLessonItems(
        items: rows,
        currentIndex: 0,
      );

      expect(items.map((item) => item.arabicText), [
        'ا',
        'ب',
        'ت',
        'ث',
        'ج',
        'ح',
        'خ',
      ]);
      expect(items.map((item) => item.transliteration), [
        'alif',
        'baa',
        'taa',
        'thaa',
        'jeem',
        'haa',
        'khaa',
      ]);
      expect(
        items.map((item) => item.transliteration),
        isNot(contains('through')),
      );
      expect(
        items.map((item) => item.transliteration),
        isNot(contains('Revision')),
      );
    });

    test('seeded Qaida lesson catalog stores readable Arabic text', () {
      final migration = File(
        'supabase/migrations/20260430020000_create_lesson_preparation.sql',
      ).readAsStringSync();

      expect(migration, contains("'ا ب ت ث'"));
      expect(migration, contains("'ا ب ت ث ج ح خ'"));
      expect(migration, contains("'alif, baa, taa, thaa, jeem, haa, khaa'"));
      expect(migration, isNot(contains('alif through khaa')));
      expect(migration, isNot(contains('Ø')));
      expect(migration, isNot(contains('Ù')));
    });

    test('Supabase migrations have unique ordered timestamp versions', () {
      final migrationFiles =
          Directory('supabase/migrations').listSync().whereType<File>().toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      final names = [
        for (final file in migrationFiles) file.uri.pathSegments.last,
      ];
      final versions = [for (final name in names) name.split('_').first];
      final sql = migrationFiles
          .map((file) => file.readAsStringSync())
          .join('\n');

      expect(versions, everyElement(matches(RegExp(r'^\d{14}$'))));
      expect(versions.toSet(), hasLength(versions.length));
      expect(
        names.indexWhere((name) => name.endsWith('create_study_planner.sql')),
        lessThan(
          names.indexWhere(
            (name) => name.endsWith('create_lesson_preparation.sql'),
          ),
        ),
      );
      expect(sql, isNot(contains('update_updated_at_column')));
      expect(sql, isNot(contains('set search_path = public')));
    });

    test('data-integrity migration secures atomic parent-owned writes', () {
      final migration = Directory('supabase/migrations')
          .listSync()
          .whereType<File>()
          .firstWhere((file) => file.path.endsWith('repair_data_integrity.sql'))
          .readAsStringSync();

      expect(migration, contains('alter column lesson_item_id type text'));
      expect(
        migration,
        contains(
          'revoke all privileges on table public.pronunciation_results from authenticated',
        ),
      );
      expect(migration, contains('to service_role;'));
      expect(migration, contains("and status in ('pending', 'uploaded')"));
      expect(
        migration,
        contains('create or replace function public.replace_future_study_plan'),
      );
      expect(migration, contains("and status = 'scheduled'"));
      expect(migration, contains('for update;'));
      expect(
        migration,
        contains('create or replace function public.record_lesson_item_result'),
      );
    });

    test('child checklist item serializes parent-owned defaults', () {
      expect(
        ChildChecklistItem.createJson(
          parentId: 'parent-1',
          childId: 'child-1',
          label: ' Wudu completed ',
          sortOrder: 1,
        ),
        {
          'parent_id': 'parent-1',
          'child_id': 'child-1',
          'label': 'Wudu completed',
          'sort_order': 1,
          'is_active': true,
        },
      );
    });

    test('child checklist item copyWith updates labels locally', () {
      const item = ChildChecklistItem(
        id: 'item-1',
        parentId: 'parent-1',
        childId: 'child-1',
        label: 'Qaida is ready',
        sortOrder: 2,
        isActive: true,
      );

      final updated = item.copyWith(label: 'Qaida and pencil are ready');

      expect(updated.id, item.id);
      expect(updated.label, 'Qaida and pencil are ready');
      expect(updated.sortOrder, item.sortOrder);
    });

    test('session checklist upsert payload stores checked item ids', () {
      final completedAt = DateTime.utc(2026, 4, 30, 12);
      expect(
        StudySessionChecklist.upsertJson(
          parentId: 'parent-1',
          childId: 'child-1',
          studyPlanItemId: 'plan-1',
          checkedItemIds: const ['item-1', 'item-2'],
          completedAt: completedAt,
        ),
        {
          'parent_id': 'parent-1',
          'child_id': 'child-1',
          'study_plan_item_id': 'plan-1',
          'checked_item_ids': ['item-1', 'item-2'],
          'completed_at': '2026-04-30T12:00:00.000Z',
        },
      );
    });

    test('default checklist labels cover Module 3 pre-class items', () {
      expect(LessonService.defaultChecklistLabels, contains('Wudu completed'));
      expect(LessonService.defaultChecklistLabels, contains('Qaida is ready'));
      expect(
        LessonService.defaultChecklistLabels,
        contains('Quiet place selected'),
      );
      expect(
        LessonService.defaultChecklistLabels,
        contains('Sitting properly'),
      );
      expect(
        LessonService.defaultChecklistLabels,
        contains('Parent is nearby'),
      );
    });

    test('lesson preparation readiness ignores stale checklist ids', () {
      final state = LessonPreparationState(
        launch: LessonLaunch(
          childId: 'child-1',
          studyPlanItemId: 'plan-1',
          takhtiNumber: 1,
          lessonDate: DateTime(2026, 6, 15),
          status: StudyPlanItemStatus.scheduled,
        ),
        child: const ChildProfile(
          id: 'child-1',
          parentId: 'parent-1',
          displayName: 'Ahmed',
          learningPace: LearningPace.standard,
          currentTakhti: 1,
          masteryThreshold: 80,
          isActive: true,
        ),
        takhti: QaidaTakhti.fallback(1),
        lessonItems: const [],
        checklistItems: const [
          ChildChecklistItem(
            id: 'item-1',
            parentId: 'parent-1',
            childId: 'child-1',
            label: 'Wudu completed',
            sortOrder: 1,
            isActive: true,
          ),
          ChildChecklistItem(
            id: 'item-2',
            parentId: 'parent-1',
            childId: 'child-1',
            label: 'Qaida is ready',
            sortOrder: 2,
            isActive: true,
          ),
        ],
        maxAttempts: 5,
        sessionChecklist: StudySessionChecklist(
          id: 'checklist-1',
          parentId: 'parent-1',
          childId: 'child-1',
          studyPlanItemId: 'plan-1',
          checkedItemIds: const ['item-1', 'stale-item'],
          completedAt: DateTime.utc(2026, 6, 15, 12),
        ),
      );

      expect(state.requiredChecklistCount, 2);
      expect(state.completedChecklistCount, 1);
      expect(state.isChecklistComplete, isFalse);
    });

    test(
      'lesson preparation screen does not auto-check saved checklist ids',
      () {
        final source = File(
          'lib/features/lessons/screens/lesson_preparation_screen.dart',
        ).readAsStringSync();

        expect(source, contains('_markChecklistSeeded'));
        expect(source, contains('_checkedIds = {}'));
        expect(source, isNot(contains('addAll(savedIds)')));
        expect(source, isNot(contains('checkedItemIds ?? const []')));
      },
    );

    test('lesson progress marks completed current and locked lesson items', () {
      const progress = LessonProgress(currentIndex: 1, totalItems: 4);

      expect(progress.progressValue, 0.5);
      expect(progress.canGoPrevious, isTrue);
      expect(progress.canGoNext, isTrue);
      expect(progress.stageFor(0), LessonProgressStage.completed);
      expect(progress.stageFor(1), LessonProgressStage.current);
      expect(progress.stageFor(2), LessonProgressStage.locked);
      expect(progress.stageFor(3), LessonProgressStage.locked);
      expect(progress.next().currentIndex, 2);
      expect(progress.previous().currentIndex, 0);
      expect(progress.restart().currentIndex, 0);
    });

    test('qaida overview screen only shows Takhti map responsibilities', () {
      final source = File(
        'lib/features/lessons/screens/lesson_content_screen.dart',
      ).readAsStringSync();

      expect(source, contains('QaidaLessonOverviewScreen'));
      expect(source, contains('LessonProgressHeader'));
      expect(source, contains('QariGuideCard'));
      expect(source, contains('QaidaItemGrid'));
      expect(source, contains('QaidaItemTile'));
      expect(source, isNot(contains('_LessonProgressChip')));
      expect(source, contains('Directionality'));
      expect(source, contains('textDirection: TextDirection.rtl'));
      expect(source, contains('Complete previous lesson first'));
      expect(source, contains('scheduledNext'));
      expect(source, contains('MashaAllah! Ready for the next word.'));
      expect(source, contains('TodayLessonCompletedLaunch'));
      expect(source, contains('fromTakhtiLessonItems'));
      expect(source, contains("title: 'Takhti \${state.takhti.takhtiNumber}'"));
      expect(source, contains('_overviewSubtitle'));
      expect(source, isNot(contains('_lessonIndex')));
      expect(source, isNot(contains("text('lessonItemProgress')")));
      expect(source, isNot(contains('Voice Practice')));
      expect(source, isNot(contains('Submit for feedback')));
      expect(source, isNot(contains('Recording status')));
    });

    test('focused practice screen contains one-item learning controls', () {
      final source = File(
        'lib/features/lessons/screens/focused_practice_screen.dart',
      ).readAsStringSync();

      expect(source, contains('FocusedPracticeScreen'));
      expect(source, contains('FocusedLetterDisplay'));
      expect(source, contains('PracticeActionPanel'));
      expect(source, contains('PracticeActionButton'));
      expect(source, contains('FocusedPracticeStatus'));
      expect(source, contains('PracticeVisitAttempts'));
      expect(source, isNot(contains("ValueKey('focus-actions-gap')")));
      expect(source, isNot(contains('QariInstructionCard')));
      expect(source, isNot(contains('PracticeControls')));
      expect(source, isNot(contains('VoicePracticePanel')));
      expect(source, contains('FeedbackPanel'));
      expect(source, contains('HoldToSpeakButton'));
      expect(source, contains('Release to send'));
      expect(source, isNot(contains('Submit for feedback')));
      expect(source, contains('Could not start recording.'));
      expect(source, contains('Could not finish recording.'));
      expect(source, contains('Hear example'));
      expect(source, isNot(contains('onListen: () {}')));
      expect(source, contains('We could not submit this recording.'));
      expect(source, contains('_friendlyAssessmentError'));
      expect(source, isNot(contains('_guidedFeedbackResult')));
      expect(
        source,
        isNot(contains('Prototype feedback shown for app review')),
      );
      expect(source, isNot(contains('error.toString()')));
      expect(source, contains('Nice try,'));
    });

    test('focused practice stops and submits one hold recording', () {
      final source = File(
        'lib/features/lessons/screens/focused_practice_screen.dart',
      ).readAsStringSync();

      expect(source, contains('bool get _hasUsableRecording'));
      expect(source, contains('_recordingBytes?.isNotEmpty == true'));
      expect(source, isNot(contains('_guidedFeedbackResult()')));
      expect(source, contains('_finishRecording({required bool submit})'));
      expect(
        source,
        contains('if (submit && bytes.isNotEmpty && !_reviewMode)'),
      );
      expect(source, contains('onPointerUp:'));
      expect(source, contains('onPointerCancel:'));
      expect(source, contains('Release to stop and send your recording.'));
    });

    test('practice success celebration dialog exposes child-friendly copy', () {
      final source = File(
        'lib/features/lessons/widgets/practice_success_celebration_dialog.dart',
      ).readAsStringSync();

      expect(source, contains('PracticeSuccessCelebrationDialog'));
      expect(source, contains('Good job'));
      expect(source, contains('MashaAllah! You pronounced it well.'));
      expect(source, isNot(contains('Score:')));
      expect(source, contains('Next word'));
      expect(source, contains('Finish lesson'));
    });

    test('today lesson completed screen exposes daily completion actions', () {
      final source = File(
        'lib/features/lessons/screens/today_lesson_completed_screen.dart',
      ).readAsStringSync();

      expect(source, contains('TodayLessonCompletedScreen'));
      expect(source, contains('Lesson complete'));
      expect(source, contains('Back to learning'));
      expect(source, contains('Practice again'));
      expect(source, isNot(contains('Back to Takhti Overview')));
      expect(source, isNot(contains('TakhtiCompletionLaunch')));
    });

    test('takhti completion screen exposes completion actions and summary', () {
      final source = File(
        'lib/features/lessons/screens/takhti_completion_screen.dart',
      ).readAsStringSync();

      expect(source, contains('TakhtiCompletionScreen'));
      expect(source, contains('Takhti completed'));
      expect(source, contains('Back to learning'));
      expect(
        source,
        contains('route.settings.name == AppRoutes.lessonContent'),
      );
      expect(source, contains('Practice again'));
      expect(source, isNot(contains('Back to Dashboard')));
      expect(source, isNot(contains('Average score')));
      expect(source, isNot(contains('Practice attempts')));
    });

    test('overview routes to completion when final current item completes', () {
      final source = File(
        'lib/features/lessons/screens/lesson_content_screen.dart',
      ).readAsStringSync();

      expect(source, contains('FocusedPracticeOutcome'));
      expect(source, contains('TakhtiCompletionLaunch'));
      expect(source, contains('AppRoutes.todayLessonCompleted'));
      expect(source, contains('AppRoutes.takhtiCompletion'));
      expect(
        source,
        isNot(contains('takhtiCompletionLaunch: completionLaunch')),
      );
      expect(source, contains('_currentPracticeIndex = practiceItems.length'));
      expect(source, contains('.fetchMetrics('));
      expect(source, contains('currentPlanAverageScore'));
      expect(source, contains('currentPlanRetryCount'));
      expect(source, contains('ref.invalidate(familyDashboardProvider)'));
      expect(source, contains('ref.invalidate(studyPlannerProvider('));
      expect(source, isNot(contains('_completedResults')));
      expect(source, isNot(contains('_retryCount')));
      expect(source, isNot(contains('required int currentPracticeIndex')));
    });

    test('lesson result persistence uses one atomic Supabase RPC', () {
      final source = File(
        'lib/features/lessons/services/lesson_session_service.dart',
      ).readAsStringSync();

      expect(source, contains("'start_lesson_session'"));
      expect(source, contains("'complete_lesson_item'"));
      expect(source, contains("'p_session_id': sessionId"));
      expect(source, contains("'p_item_id': itemId"));
      expect(source, contains("'p_result_id': result.id"));
      expect(source, isNot(contains('completeTodaySession')));
      expect(source, isNot(contains(".from('qaida_item_progress').upsert")));
    });

    test('completion metrics use the server assessment aggregate', () {
      final source = File(
        'lib/features/lessons/services/takhti_completion_service.dart',
      ).readAsStringSync();
      expect(source, contains('takhti_assessment_metrics'));
      expect(source, contains('currentPlanRetryCount'));
      expect(source, isNot(contains(".from('takhti_completions').upsert")));
    });

    test('daily lesson session migration stores parent owned queue rows', () {
      final migration = File(
        'supabase/migrations/20260702000000_create_lesson_sessions.sql',
      ).readAsStringSync();

      expect(
        migration,
        contains('create table if not exists public.lesson_sessions'),
      );
      expect(
        migration,
        contains('create table if not exists public.qaida_item_progress'),
      );
      expect(migration, contains('scheduled_item_ids'));
      expect(migration, contains('completed_item_ids'));
      expect(migration, contains('current_item_id'));
      expect(migration, contains('enable row level security'));
      expect(
        migration,
        contains(
          'grant select, insert, update on public.lesson_sessions to authenticated',
        ),
      );
      expect(
        migration,
        contains(
          'grant select, insert, update on public.qaida_item_progress to authenticated',
        ),
      );
    });

    test('takhti completion migration stores parent-owned completion rows', () {
      final migration = File(
        'supabase/migrations/20260702010000_create_takhti_completions.sql',
      ).readAsStringSync();

      expect(
        migration,
        contains('create table if not exists public.takhti_completions'),
      );
      expect(migration, contains('takhti_completed'));
      expect(migration, contains('completed_at'));
      expect(migration, contains('enable row level security'));
      expect(
        migration,
        contains(
          'grant select, insert, update on public.takhti_completions to authenticated',
        ),
      );
    });

    test('pronunciation result parses scores and retry status safely', () {
      final result = PronunciationResult.fromJson({
        'id': 'result-1',
        'attempt_id': 'attempt-1',
        'parent_id': 'parent-1',
        'child_id': 'child-1',
        'accuracy_score': 72.4,
        'fluency_score': 81,
        'completeness_score': 90,
        'pronunciation_score': 76.8,
        'passed': false,
        'weak_letters': ['ح', 'ب'],
        'makharij_hints': ['Try making ح from the throat.'],
        'feedback': 'Read slowly and repeat with your parent.',
        'provider': 'demo_fallback',
        'created_at': '2026-07-01T09:30:00.000Z',
      });

      expect(result.needsRetry, isFalse);
      expect(result.eligibleForMastery, isFalse);
      expect(result.primaryScoreLabel, 'Not assessed');
      expect(result.weakLetters, ['ح', 'ب']);
      expect(result.makharijHints, ['Try making ح from the throat.']);
      expect(result.providerLabel, 'Assessment');
      expect(result.createdAt, DateTime.utc(2026, 7, 1, 9, 30));
    });

    test('practice visit allows an early pass and then closes', () {
      final visit = PracticeVisitAttempts(maxAttempts: 5);

      visit.recordAssessment(passed: true);

      expect(visit.assessedAttempts, 1);
      expect(visit.passed, isTrue);
      expect(visit.canAssess, isFalse);
      expect(visit.limitReached, isFalse);
    });

    test('practice visit retries below limit and blocks at limit', () {
      final visit = PracticeVisitAttempts(maxAttempts: 3);

      visit.recordAssessment(passed: false);
      visit.recordAssessment(passed: false);
      expect(visit.canAssess, isTrue);

      visit.recordAssessment(passed: false);
      expect(visit.assessedAttempts, 3);
      expect(visit.limitReached, isTrue);
      expect(() => visit.recordAssessment(passed: false), throwsStateError);
    });

    test('failed transport and a reopened visit do not carry attempts', () {
      final firstVisit = PracticeVisitAttempts(maxAttempts: 3);
      expect(firstVisit.assessedAttempts, 0);

      firstVisit.recordAssessment(passed: false);
      final reopenedVisit = PracticeVisitAttempts(maxAttempts: 3);
      expect(reopenedVisit.assessedAttempts, 0);
      expect(reopenedVisit.canAssess, isTrue);
    });

    test(
      'lesson assessment launch supports result and latest-child lookup',
      () {
        const byResult = LessonAssessmentLaunch.forResult(
          resultId: 'result-1',
          childId: 'child-1',
          masteryThreshold: 80,
        );
        const latest = LessonAssessmentLaunch.latestForChild(
          childId: 'child-1',
          masteryThreshold: 75,
        );

        expect(byResult.resultId, 'result-1');
        expect(byResult.fetchLatestForChild, isFalse);
        expect(byResult.previewDetail, isNull);
        expect(latest.resultId, isNull);
        expect(latest.fetchLatestForChild, isTrue);
        expect(latest.masteryThreshold, 75);
        expect(latest.previewDetail, isNull);
      },
    );

    test('assessment edge function uses only the paired Modal service', () {
      final source = File(
        'supabase/functions/assess-recitation/runner.ts',
      ).readAsStringSync();
      expect(source, contains('assessWithModal'));
      expect(source, contains('parseModalAssessment'));
      expect(source, contains('compare_zipformer: true'));
      expect(source, isNot(contains('AZURE_')));
      expect(source, isNot(contains('demo_fallback')));
    });

    test('online reference synthesis is removed', () {
      expect(
        File('supabase/functions/synthesize-reference/index.ts').existsSync(),
        isFalse,
      );
      expect(
        File('supabase/config.toml').readAsStringSync(),
        isNot(contains('functions.synthesize-reference')),
      );
      expect(
        File(
          'lib/features/lessons/services/lesson_assessment_service.dart',
        ).readAsStringSync(),
        isNot(contains('fetchReferenceAudio')),
      );
    });

    test('module 6 migration keeps letter results server-authored', () {
      final migrationFile = Directory('supabase/migrations')
          .listSync()
          .whereType<File>()
          .firstWhere(
            (file) =>
                file.path.endsWith('create_pronunciation_letter_results.sql'),
          );
      final migration = migrationFile.readAsStringSync();

      expect(
        migration,
        contains('create table if not exists public.makharij_rules'),
      );
      expect(
        migration,
        contains(
          'create table if not exists public.pronunciation_letter_results',
        ),
      );
      expect(
        migration,
        contains(
          'alter table public.pronunciation_letter_results enable row level security',
        ),
      );
      expect(
        migration,
        isNot(
          contains(
            'grant select, insert, update on public.pronunciation_letter_results to authenticated',
          ),
        ),
      );
      expect(
        migration,
        contains(
          'grant select on public.pronunciation_letter_results to authenticated',
        ),
      );
      expect(
        migration,
        contains('grant select on public.makharij_rules to authenticated'),
      );
    });

    test('truthful letter-source migration is non-destructive', () {
      final migration = File(
        'supabase/migrations/20260828063432_make_letter_assessment_sources_truthful.sql',
      ).readAsStringSync();

      expect(migration, contains('add column if not exists detail_source'));
      expect(migration, contains('alter column letter_score drop not null'));
      expect(migration, contains("set detail_source = 'rule_mapped_legacy'"));
      expect(migration, contains("'azure_detail'"));
      expect(migration, isNot(contains('delete from')));
      expect(migration, isNot(contains('drop table')));
    });

    test('assessment service exposes friendly submission failures', () {
      final source = File(
        'lib/features/lessons/services/lesson_assessment_service.dart',
      ).readAsStringSync();

      expect(source, contains('AssessmentSubmissionException'));
      expect(source, contains('audioBytes.isEmpty'));
      expect(source, contains('Recording is empty.'));
      expect(source, contains('Assessment result was not returned.'));
    });

  });
}

StudyPlanItem _planItem({
  required String id,
  required String childId,
  required int takhtiNumber,
  required DateTime lessonDate,
  required StudyPlanItemStatus status,
}) {
  final month = lessonDate.month.toString().padLeft(2, '0');
  final day = lessonDate.day.toString().padLeft(2, '0');
  return StudyPlanItem.fromJson({
    'id': id,
    'routine_id': 'routine-1',
    'child_id': childId,
    'parent_id': 'parent-1',
    'takhti_number': takhtiNumber,
    'lesson_date': '${lessonDate.year}-$month-$day',
    'session_time': '17:00:00',
    'session_minutes': 30,
    'reminder_minutes_before': 60,
    'status': status.value,
  });
}
