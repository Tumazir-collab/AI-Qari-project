import 'dart:async';
import 'dart:io';

import 'package:ai_qari_project/features/auth/services/auth_service.dart';
import 'package:ai_qari_project/features/auth/utils/auth_validators.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/family/models/study_routine.dart';
import 'package:ai_qari_project/features/lessons/models/child_checklist_item.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_lesson_item.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_takhti.dart';
import 'package:ai_qari_project/features/lessons/models/study_session_checklist.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:flutter_test/flutter_test.dart';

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
        'is_active': true,
      });
    });

    test(
      'study routine input normalizes days and stores reminder metadata',
      () {
        const input = StudyRoutineInput(
          childId: 'child-1',
          studyDays: [5, 1, 5, 8, 3],
          sessionTime: '17:30:00',
          sessionMinutes: 30,
          reminderMinutesBefore: 60,
        );

        expect(input.normalizedStudyDays, [1, 3, 5]);
        expect(input.toUpsertJson('parent-1'), {
          'child_id': 'child-1',
          'parent_id': 'parent-1',
          'study_days': [1, 3, 5],
          'session_time': '17:30:00',
          'session_minutes': 30,
          'reminder_minutes_before': 60,
          'is_active': true,
        });
      },
    );

    test('study plan item serializes generated Takhti schedule rows', () {
      final row = StudyPlanItem.createJson(
        routineId: 'routine-1',
        childId: 'child-1',
        parentId: 'parent-1',
        takhtiNumber: 4,
        lessonDate: DateTime(2026, 4, 30),
        sessionTime: '17:30:00',
        sessionMinutes: 30,
        reminderMinutesBefore: 60,
      );

      expect(row, {
        'routine_id': 'routine-1',
        'child_id': 'child-1',
        'parent_id': 'parent-1',
        'takhti_number': 4,
        'lesson_date': '2026-04-30',
        'session_time': '17:30:00',
        'session_minutes': 30,
        'reminder_minutes_before': 60,
        'status': 'scheduled',
      });
    });
  });

  group('Lesson preparation models', () {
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
  });
}
