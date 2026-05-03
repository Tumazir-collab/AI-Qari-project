import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/lesson_launch.dart';
import '../models/lesson_preparation_state.dart';
import '../services/lesson_service.dart';

final lessonServiceProvider = Provider<LessonService>((ref) {
  return LessonService();
});

final lessonPreparationProvider =
    AsyncNotifierProvider.family<
      LessonPreparationViewModel,
      LessonPreparationState,
      LessonLaunch
    >(LessonPreparationViewModel.new);

class LessonPreparationViewModel extends AsyncNotifier<LessonPreparationState> {
  LessonPreparationViewModel(this.launch);

  final LessonLaunch launch;

  @override
  Future<LessonPreparationState> build() {
    return ref.read(lessonServiceProvider).fetchPreparation(launch);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() {
      return ref.read(lessonServiceProvider).fetchPreparation(launch);
    });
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
    state = AsyncData(
      current.copyWith(
        checklistItems: [
          for (final item in current.checklistItems)
            if (item.id != itemId) item,
        ],
      ),
    );
  }

  Future<bool> completeChecklist(List<String> checkedItemIds) async {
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
          launch: launch,
          checkedItemIds: requiredIds.toList()..sort(),
        );
    state = AsyncData(current.copyWith(sessionChecklist: saved));
    return true;
  }
}
