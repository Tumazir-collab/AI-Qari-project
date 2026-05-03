import 'child_profile.dart';
import 'family_settings.dart';

class FamilyDashboardState {
  const FamilyDashboardState({
    required this.settings,
    required this.children,
    this.selectedChildId,
  });

  final FamilySettings settings;
  final List<ChildProfile> children;
  final String? selectedChildId;

  ChildProfile? get selectedChild {
    for (final child in children) {
      if (child.id == selectedChildId) {
        return child;
      }
    }
    return children.isEmpty ? null : children.first;
  }

  FamilyDashboardState copyWith({
    FamilySettings? settings,
    List<ChildProfile>? children,
    String? selectedChildId,
  }) {
    return FamilyDashboardState(
      settings: settings ?? this.settings,
      children: children ?? this.children,
      selectedChildId: selectedChildId ?? this.selectedChildId,
    );
  }
}
