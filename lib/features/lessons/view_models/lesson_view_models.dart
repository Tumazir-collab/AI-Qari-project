import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/learner_curriculum_service.dart';

import '../models/lesson_launch.dart';
import '../models/lesson_assessment_detail.dart';
import '../models/lesson_assessment_launch.dart';
import '../models/lesson_preparation_state.dart';
import '../models/lesson_session.dart';
import '../models/qari_guide.dart';
import '../services/lesson_assessment_service.dart';
import '../services/lesson_assessment_detail_service.dart';
import '../services/lesson_service.dart';
import '../services/lesson_session_service.dart';
import '../services/takhti_completion_service.dart';

final learnerCurriculumServiceProvider = Provider<LearnerCurriculumService>(
  (ref) => LearnerCurriculumService(),
);

final lessonServiceProvider = Provider<LessonService>((ref) {
  return LessonService();
});

final lessonAssessmentServiceProvider = Provider<LessonAssessmentService>((
  ref,
) {
  return LessonAssessmentService();
});

final lessonAssessmentDetailServiceProvider =
    Provider<LessonAssessmentDetailService>((ref) {
      return LessonAssessmentDetailService();
    });

final takhtiCompletionServiceProvider = Provider<TakhtiCompletionService>((
  ref,
) {
  return TakhtiCompletionService();
});

final lessonSessionServiceProvider = Provider<LessonSessionService>((ref) {
  return LessonSessionService();
});

final lessonPreparationProvider =
    AsyncNotifierProvider.family<
      LessonPreparationViewModel,
      LessonPreparationState,
      LessonLaunch
    >(LessonPreparationViewModel.new);

final parentLessonPreparationProvider = AsyncNotifierProvider.autoDispose
    .family<LessonPreparationViewModel, LessonPreparationState, LessonLaunch>(
      (launch) => LessonPreparationViewModel(launch, settingsOnly: true),
    );

final lessonAssessmentDetailProvider =
    AsyncNotifierProvider.family<
      LessonAssessmentDetailViewModel,
      LessonAssessmentDetail,
      LessonAssessmentLaunch
    >(LessonAssessmentDetailViewModel.new);

class LessonAssessmentDetailViewModel
    extends AsyncNotifier<LessonAssessmentDetail> {
  LessonAssessmentDetailViewModel(this.launch);

  final LessonAssessmentLaunch launch;

  @override
  Future<LessonAssessmentDetail> build() {
    final previewDetail = launch.previewDetail;
    if (previewDetail != null) {
      return Future.value(previewDetail);
    }
    final service = ref.read(lessonAssessmentDetailServiceProvider);
    if (launch.resultId != null) {
      return service.fetchByResultId(launch.resultId!);
    }
    return service.fetchLatestForChild(launch.childId);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    final updated = await AsyncValue.guard(build);
    if (ref.mounted) state = updated;
  }
}

class LessonPreparationViewModel extends AsyncNotifier<LessonPreparationState> {
  LessonPreparationViewModel(this.launch, {this.settingsOnly = false});

  final bool settingsOnly;

  final LessonLaunch launch;

  @override
  Future<LessonPreparationState> build() {
    return settingsOnly
        ? ref.read(lessonServiceProvider).fetchPreparationSettings(launch)
        : ref.read(lessonServiceProvider).fetchPreparation(launch);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    final updated = await AsyncValue.guard(() {
      return settingsOnly
          ? ref.read(lessonServiceProvider).fetchPreparationSettings(launch)
          : ref.read(lessonServiceProvider).fetchPreparation(launch);
    });
    if (ref.mounted) state = updated;
  }

  void updateLessonSession(LessonSession session) {
    final current = state.value;
    if (current != null) {
      state = AsyncData(current.copyWith(lessonSession: session));
    }
  }

  Future<void> addChecklistItem(String label) async {
    final trimmed = label.trim();
    if (trimmed.length < 2) {
      return;
    }
    final current = state.value;
    if (current == null) {
      return;
    }

    final item = await ref
        .read(lessonServiceProvider)
        .addChecklistItem(
          childId: launch.childId,
          label: trimmed,
          sortOrder: current.checklistItems.length + 1,
        );
    if (!ref.mounted) return;
    state = AsyncData(
      current.copyWith(checklistItems: [...current.checklistItems, item]),
    );
  }

  Future<void> removeChecklistItem(String itemId) async {
    final current = state.value;
    if (current == null || current.checklistItems.length <= 1) {
      return;
    }
    await ref.read(lessonServiceProvider).deactivateChecklistItem(itemId);
    if (!ref.mounted) return;
    state = AsyncData(
      current.copyWith(
        checklistItems: [
          for (final item in current.checklistItems)
            if (item.id != itemId) item,
        ],
      ),
    );
  }

  Future<void> updateChecklistItemLabel({
    required String itemId,
    required String label,
  }) async {
    final trimmed = label.trim();
    if (trimmed.length < 2) {
      return;
    }
    final current = state.value;
    if (current == null) {
      return;
    }
    final updated = await ref
        .read(lessonServiceProvider)
        .updateChecklistItemLabel(itemId: itemId, label: trimmed);
    if (!ref.mounted) return;
    state = AsyncData(
      current.copyWith(
        checklistItems: [
          for (final item in current.checklistItems)
            if (item.id == itemId) updated else item,
        ],
      ),
    );
  }

  Future<void> updateQariGuide(QariGuide guide) async {
    final current = state.value;
    if (current == null || current.child.qariGuideId == guide.id) {
      return;
    }
    final child = await ref
        .read(lessonServiceProvider)
        .updateChildQariGuide(childId: launch.childId, qariGuideId: guide.id);
    if (!ref.mounted) return;
    state = AsyncData(current.copyWith(child: child));
  }

  Future<bool> completeChecklist(List<String> checkedItemIds) async {
    if (settingsOnly) return false;
    final current = state.value;
    if (current == null) {
      return false;
    }

    final requiredIds = current.checklistItems.map((item) => item.id).toSet();
    final checkedIds = checkedItemIds.toSet();
    if (!checkedIds.containsAll(requiredIds)) {
      return false;
    }

    final saved = await ref
        .read(lessonServiceProvider)
        .saveSessionChecklist(
          launch: current.launch,
          checkedItemIds: requiredIds.toList()..sort(),
        );
    if (ref.mounted) {
      state = AsyncData(current.copyWith(sessionChecklist: saved));
    }
    return true;
  }
}
