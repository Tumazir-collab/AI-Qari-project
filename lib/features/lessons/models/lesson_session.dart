import '../../family/models/learner_rewards_summary.dart';
import '../../family/models/child_profile.dart';
import 'focused_practice_launch.dart';
import 'lesson_launch.dart';

enum LessonSessionStatus {
  notStarted('not_started'),
  inProgress('in_progress'),
  completed('completed');

  const LessonSessionStatus(this.value);

  final String value;

  static LessonSessionStatus fromValue(String? value) {
    return LessonSessionStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => LessonSessionStatus.notStarted,
    );
  }
}

class LessonSession {
  const LessonSession({
    required this.id,
    required this.childId,
    required this.studyPlanItemId,
    required this.takhtiNumber,
    required this.scheduledDate,
    required this.scheduledItemIds,
    required this.completedItemIds,
    required this.currentItemId,
    required this.status,
    this.skippedItemIds = const [],
    this.skippedWordIds = const [],
    this.startedAt,
    this.completedAt,
    this.newReward,
  });

  final String id;
  final String childId;
  final String studyPlanItemId;
  final int takhtiNumber;
  final DateTime scheduledDate;
  final List<String> scheduledItemIds;
  final List<String> completedItemIds;
  final List<String> skippedItemIds;
  final List<String> skippedWordIds;
  final String? currentItemId;
  final LessonSessionStatus status;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final LearnerRewardGrant? newReward;

  bool get hasRemainingScheduled => currentItemId != null;

  int get completedScheduledCount {
    final completed = completedItemIds.toSet();
    return scheduledItemIds.where(completed.contains).length;
  }

  factory LessonSession.fromJson(Map<String, dynamic> json) {
    return LessonSession(
      id: json['id'] as String,
      newReward: LearnerRewardGrant.fromJson(json['new_reward']),
      childId: json['child_id'] as String,
      studyPlanItemId: json['study_plan_item_id'] as String,
      takhtiNumber: json['takhti_number'] as int? ?? 1,
      scheduledDate: DateTime.parse(json['scheduled_date'] as String),
      scheduledItemIds: _stringList(json['scheduled_item_ids']),
      completedItemIds: _stringList(json['completed_item_ids']),
      skippedItemIds: _stringList(json['skipped_item_ids']),
      skippedWordIds: _stringList(json['skipped_word_ids']),
      currentItemId: json['current_item_id'] as String?,
      status: LessonSessionStatus.fromValue(json['status'] as String?),
      startedAt: DateTime.tryParse(json['started_at']?.toString() ?? ''),
      completedAt: DateTime.tryParse(json['completed_at']?.toString() ?? ''),
    );
  }

  static LessonSession local({
    required LessonLaunch launch,
    required List<QaidaPracticeItem> allTakhtiItems,
    required ChildProfile child,
    List<String> completedItemIds = const [],
  }) {
    final completed = completedItemIds.toSet();
    final queueSize = queueSizeFor(
      learningPace: child.learningPace,
      sessionMinutes: launch.sessionMinutes,
    );
    final scheduledItemIds = allTakhtiItems
        .where((item) => !completed.contains(item.id))
        .take(queueSize)
        .map((item) => item.id)
        .toList();
    final currentItemId = _firstUncompleted(scheduledItemIds, completed);

    return LessonSession(
      id: 'local-${launch.studyPlanItemId}',
      childId: launch.childId,
      studyPlanItemId: launch.studyPlanItemId,
      takhtiNumber: launch.takhtiNumber,
      scheduledDate: _dateOnly(launch.lessonDate),
      scheduledItemIds: scheduledItemIds,
      completedItemIds: completedItemIds,
      currentItemId: currentItemId,
      status: currentItemId == null
          ? LessonSessionStatus.completed
          : LessonSessionStatus.inProgress,
    );
  }

  static int queueSizeFor({
    required LearningPace learningPace,
    required int sessionMinutes,
  }) {
    final base = switch (learningPace) {
      LearningPace.relaxed => 1,
      LearningPace.standard => 2,
      LearningPace.accelerated => 3,
    };
    final durationBonus = sessionMinutes >= 45 ? 1 : 0;
    return (base + durationBonus).clamp(1, 4);
  }

  LessonSession completeItem(String itemId) {
    if (itemId != currentItemId) {
      return this;
    }

    final completed = <String>{...completedItemIds, itemId};
    final nextItemId = _firstUncompleted(scheduledItemIds, {
      ...completed,
      ...skippedItemIds,
    });
    return copyWith(
      completedItemIds: completed.toList(),
      skippedItemIds: skippedItemIds.where((id) => id != itemId).toList(),
      skippedWordIds: skippedWordIds.where((id) => id != itemId).toList(),
      currentItemId: nextItemId,
      clearCurrentItemId: nextItemId == null,
      status: nextItemId == null
          ? LessonSessionStatus.completed
          : LessonSessionStatus.inProgress,
    );
  }

  LessonSession copyWith({
    List<String>? scheduledItemIds,
    List<String>? completedItemIds,
    List<String>? skippedItemIds,
    List<String>? skippedWordIds,
    String? currentItemId,
    bool clearCurrentItemId = false,
    LessonSessionStatus? status,
  }) {
    return LessonSession(
      id: id,
      childId: childId,
      studyPlanItemId: studyPlanItemId,
      takhtiNumber: takhtiNumber,
      scheduledDate: scheduledDate,
      scheduledItemIds: scheduledItemIds ?? this.scheduledItemIds,
      completedItemIds: completedItemIds ?? this.completedItemIds,
      skippedItemIds: skippedItemIds ?? this.skippedItemIds,
      skippedWordIds: skippedWordIds ?? this.skippedWordIds,
      currentItemId: clearCurrentItemId
          ? null
          : currentItemId ?? this.currentItemId,
      status: status ?? this.status,
      startedAt: startedAt,
      completedAt: completedAt,
    );
  }

  static List<String> _stringList(Object? value) {
    return [for (final item in (value as List? ?? const [])) item.toString()];
  }

  static String? _firstUncompleted(
    List<String> scheduledItemIds,
    Set<String> completed,
  ) {
    for (final id in scheduledItemIds) {
      if (!completed.contains(id)) {
        return id;
      }
    }
    return null;
  }

  static DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }
}
