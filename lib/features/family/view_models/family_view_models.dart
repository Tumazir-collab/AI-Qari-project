import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_language.dart';
import '../models/child_profile.dart';
import '../models/family_dashboard_state.dart';
import '../models/family_settings.dart';
import '../services/family_service.dart';

final familyServiceProvider = Provider<FamilyService>((ref) {
  return FamilyService();
});

final familyDashboardProvider =
    AsyncNotifierProvider<FamilyDashboardViewModel, FamilyDashboardState>(
      FamilyDashboardViewModel.new,
    );

final appStringsProvider = Provider<AppStrings>((ref) {
  return const AppStrings();
});

class FamilyDashboardViewModel extends AsyncNotifier<FamilyDashboardState> {
  @override
  Future<FamilyDashboardState> build() async {
    final service = ref.read(familyServiceProvider);
    final settings = await service.fetchOrCreateSettings();
    final children = await service.fetchChildren();
    return FamilyDashboardState(
      settings: settings,
      children: children,
      selectedChildId: children.isEmpty ? null : children.first.id,
    );
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(build);
  }

  void selectChild(String childId) {
    final current = state.value;
    if (current == null) {
      return;
    }
    state = AsyncData(current.copyWith(selectedChildId: childId));
  }

  Future<void> addChild(ChildProfileInput input) async {
    final current = state.value;
    final child = await ref.read(familyServiceProvider).addChild(input);
    final children = [...?current?.children, child];
    state = AsyncData(
      FamilyDashboardState(
        settings:
            current?.settings ??
            FamilySettings.defaults(
              ref.read(familyServiceProvider).currentParentId,
            ),
        children: children,
        selectedChildId: child.id,
      ),
    );
  }

  Future<void> updateChild({
    required String childId,
    required ChildProfileInput input,
  }) async {
    final current = state.value;
    final child = await ref
        .read(familyServiceProvider)
        .updateChild(childId: childId, input: input);
    final children = [
      for (final existing in current?.children ?? <ChildProfile>[])
        if (existing.id == childId) child else existing,
    ];
    state = AsyncData(
      FamilyDashboardState(
        settings:
            current?.settings ??
            FamilySettings.defaults(
              ref.read(familyServiceProvider).currentParentId,
            ),
        children: children,
        selectedChildId: childId,
      ),
    );
  }

  Future<void> saveSettings(FamilySettings settings) async {
    final saved = await ref.read(familyServiceProvider).saveSettings(settings);
    final current = state.value;
    state = AsyncData(
      FamilyDashboardState(
        settings: saved,
        children: current?.children ?? const [],
        selectedChildId: current?.selectedChildId,
      ),
    );
  }

  Future<void> deactivateChild({required String childId}) async {
    await ref.read(familyServiceProvider).deactivateChild(childId: childId);
    await refresh();
  }
}
