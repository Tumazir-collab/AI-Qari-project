import 'dart:async';

import 'package:ai_qari_project/features/auth/services/auth_service.dart';
import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/services/family_service.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/family/models/study_planner_state.dart';
import 'package:ai_qari_project/features/family/models/study_routine.dart';
import 'package:ai_qari_project/features/family/services/study_planner_service.dart';
import 'package:ai_qari_project/features/family/view_models/study_planner_view_models.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_preparation_state.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_takhti.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  for (final fails in [false, true]) {
    test(
      'lesson refresh survives disposal (${fails ? 'failure' : 'success'})',
      () async {
        final service = _Lesson();
        final container = ProviderContainer(
          overrides: [lessonServiceProvider.overrideWithValue(service)],
        );
        final provider = parentLessonPreparationProvider(_Lesson.launch);
        container.listen(provider, (_, __) {});
        await container.read(provider.future);
        final pending = container.read(provider.notifier).refresh();
        final expectation = expectLater(pending, completes);
        container.dispose();
        if (fails) {
          service.reply.completeError(StateError('Offline'));
        } else {
          service.reply.complete(_Lesson.preparation);
        }
        await expectation;
      },
    );
  }
  for (final operation in ['login', 'signup', 'reset', 'logout']) {
    for (final fails in [false, true]) {
      test(
        '$operation finishes after disposal (${fails ? 'failure' : 'success'})',
        () async {
          final service = _Auth();
          final container = ProviderContainer(
            overrides: [authServiceProvider.overrideWithValue(service)],
          );
          final provider = switch (operation) {
            'signup' => signupViewModelProvider,
            'logout' => homeAuthViewModelProvider,
            _ => loginViewModelProvider,
          };
          container.listen(provider, (_, __) {});
          final Future<Object> pending = switch (operation) {
            'login' =>
              container
                  .read(loginViewModelProvider.notifier)
                  .signInWithEmail(
                    email: 'parent@example.com',
                    password: 'password',
                  ),
            'signup' =>
              container
                  .read(signupViewModelProvider.notifier)
                  .signUpWithEmail(
                    email: 'parent@example.com',
                    password: 'password',
                    fullName: 'Parent',
                    termsAccepted: true,
                  ),
            'reset' =>
              container
                  .read(loginViewModelProvider.notifier)
                  .sendPasswordResetEmail('parent@example.com'),
            _ => container.read(homeAuthViewModelProvider.notifier).signOut(),
          };
          final expectation = expectLater(pending, completes);
          container.dispose();
          if (fails) {
            service.barrier.completeError(
              const AuthException('Network unavailable'),
            );
          } else {
            service.barrier.complete();
          }
          await expectation;
        },
      );
    }
  }

  for (final operation in ['name', 'settings', 'delete', 'add', 'update']) {
    test('family $operation tolerates disposal during request', () async {
      final service = _Family();
      final container = ProviderContainer(
        overrides: [familyServiceProvider.overrideWithValue(service)],
      );
      container.listen(familyDashboardProvider, (_, __) {});
      await container.read(familyDashboardProvider.future);
      final vm = container.read(familyDashboardProvider.notifier);
      final pending = switch (operation) {
        'name' => vm.updateParentName('Updated'),
        'settings' => vm.saveSettings(FamilySettings.defaults('parent')),
        'delete' => vm.deleteChild(childId: 'child'),
        'add' => vm.addChild(_input),
        _ => vm.updateChild(childId: 'child', input: _input),
      };
      final expectation = expectLater(pending, completes);
      container.dispose();
      service.barrier.complete();
      await expectation;
      await Future<void>.delayed(Duration.zero);
    });
  }

  for (final operation in ['add', 'update']) {
    test('family $operation preserves a concurrent settings update', () async {
      final service = _Family();
      final container = ProviderContainer(
        overrides: [familyServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      container.listen(familyDashboardProvider, (_, __) {});
      await container.read(familyDashboardProvider.future);
      final vm = container.read(familyDashboardProvider.notifier);
      final pending = operation == 'add'
          ? vm.addChild(_input)
          : vm.updateChild(childId: 'child', input: _input);
      service.immediateSettings = true;
      await vm.saveSettings(
        FamilySettings.defaults('parent').copyWith(sessionMinutes: 45),
      );
      service.barrier.complete();
      await pending;
      expect(
        container
            .read(familyDashboardProvider)
            .requireValue
            .settings
            .sessionMinutes,
        45,
      );
    });
  }

  for (final operation in ['status', 'reschedule', 'refresh', 'routine']) {
    for (final duringRead in [false, true]) {
      if (duringRead && (operation == 'routine' || operation == 'refresh')) {
        continue;
      }
      test(
        'planner $operation survives disposal during ${duringRead ? 'reload' : 'request'}',
        () async {
          final service = _Planner()
            ..delayRead = duringRead || operation == 'refresh';
          final container = ProviderContainer(
            overrides: [studyPlannerServiceProvider.overrideWithValue(service)],
          );
          final provider = studyPlannerProvider('child');
          container.listen(provider, (_, __) {});
          await container.read(provider.future);
          final vm = container.read(provider.notifier);
          final pending = switch (operation) {
            'status' => vm.updatePlanItemStatus(
              itemId: 'plan',
              status: StudyPlanItemStatus.skipped,
            ),
            'reschedule' => vm.reschedulePlanItemDate(
              itemId: 'plan',
              newDate: DateTime(2026, 10, 16),
            ),
            'routine' => vm.saveRoutineAndGeneratePlan(
              const StudyRoutineInput(
                childId: 'child',
                studyDays: [1],
                sessionTime: '17:00',
                sessionMinutes: 30,
                reminderMinutesBefore: 60,
              ),
            ),
            _ => vm.refresh(),
          };
          final expectation = expectLater(pending, completes);
          if (duringRead) await service.reloadStarted.future;
          container.dispose();
          service.barrier.complete();
          await expectation;
          if (!duringRead && operation != 'refresh') expect(service.reads, 1);
        },
      );
    }
  }
}

const _child = ChildProfile(
  id: 'child',
  parentId: 'parent',
  displayName: 'Learner',
  learningPace: LearningPace.standard,
  currentTakhti: 1,
  masteryThreshold: 80,
  isActive: true,
);
const _input = ChildProfileInput(
  displayName: 'Learner',
  learningPace: LearningPace.standard,
  currentTakhti: 1,
  masteryThreshold: 80,
);

class _Planner implements StudyPlannerService {
  final barrier = Completer<void>();
  final reloadStarted = Completer<void>();
  bool delayRead = false;
  int reads = 0;
  static const value = StudyPlannerState(
    child: _child,
    routine: null,
    planItems: [],
  );
  @override
  Future<StudyPlannerState> fetchPlanner(String childId) async {
    if (++reads > 1) {
      reloadStarted.complete();
      if (delayRead) await barrier.future;
    }
    return value;
  }

  @override
  Future<void> updatePlanItemStatus({
    required String childId,
    required String itemId,
    required StudyPlanItemStatus status,
  }) async {
    if (!delayRead) await barrier.future;
  }

  @override
  Future<void> reschedulePlanItemDate({
    required String childId,
    required String itemId,
    required DateTime newDate,
  }) async {
    if (!delayRead) await barrier.future;
  }

  @override
  Future<StudyPlannerState> saveRoutineAndGeneratePlan({
    required StudyRoutineInput input,
    required int startTakhti,
    required LearningPace learningPace,
    DateTime? startDate,
  }) async {
    await barrier.future;
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements AuthService {
  final barrier = Completer<void>();
  @override
  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await barrier.future;
    return AuthResponse();
  }

  @override
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required bool termsAccepted,
  }) => signInWithEmail(email: email, password: password);
  @override
  Future<void> signOut() => barrier.future;
  @override
  Future<void> sendPasswordResetEmail(String email) => barrier.future;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Lesson implements LessonService {
  final reply = Completer<LessonPreparationState>();
  int reads = 0;
  static final launch = LessonLaunch(
    childId: 'child',
    studyPlanItemId: 'plan',
    takhtiNumber: 1,
    lessonDate: DateTime(2026, 10, 15),
    status: StudyPlanItemStatus.scheduled,
  );
  static final preparation = LessonPreparationState(
    launch: launch,
    child: _child,
    takhti: const QaidaTakhti(
      takhtiNumber: 1,
      title: 'Takhti 1',
      isActive: true,
    ),
    lessonItems: [],
    checklistItems: [],
    maxAttempts: 5,
  );
  @override
  Future<LessonPreparationState> fetchPreparationSettings(
    LessonLaunch launch,
  ) async => ++reads == 1 ? preparation : reply.future;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Family implements FamilyService {
  final barrier = Completer<void>();
  bool immediateSettings = false;
  @override
  String get currentParentId => 'parent';
  @override
  String get parentName => 'Parent';
  @override
  Future<FamilySettings> fetchOrCreateSettings() async =>
      FamilySettings.defaults('parent');
  @override
  Future<List<ChildProfile>> fetchChildren() async => [_child];
  @override
  Future<Map<String, ChildLearningSummary>> fetchLearningSummaries(
    List<ChildProfile> children,
  ) async => {};
  @override
  Future<String> updateParentName(String name) async {
    await barrier.future;
    return name;
  }

  @override
  Future<FamilySettings> saveSettings(FamilySettings settings) async {
    if (!immediateSettings) await barrier.future;
    return settings;
  }

  @override
  Future<ChildProfile> addChild(ChildProfileInput input) async {
    await barrier.future;
    return _child;
  }

  @override
  Future<ChildProfile> updateChild({
    required String childId,
    required ChildProfileInput input,
  }) async {
    await barrier.future;
    return _child;
  }

  @override
  Future<void> deleteChild({required String childId}) => barrier.future;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
