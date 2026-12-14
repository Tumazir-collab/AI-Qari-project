class LearnerRewardGrant {
  const LearnerRewardGrant({
    required this.id,
    required this.stars,
    required this.kind,
  });
  final String id;
  final int stars;
  final String kind;

  static LearnerRewardGrant? fromJson(Object? value) {
    if (value is! Map || value['id'] is! String || value['stars'] is! num) {
      return null;
    }
    return LearnerRewardGrant(
      id: value['id'] as String,
      stars: (value['stars'] as num).toInt(),
      kind: value['kind']?.toString() ?? '',
    );
  }
}

class LearnerStudyDay {
  const LearnerStudyDay({required this.date, required this.status});
  final DateTime date;
  final String status;
}

class LearnerRewardsSummary {
  const LearnerRewardsSummary({
    this.totalStars = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.hasActiveRoutine = false,
    this.todayEffortEarned = false,
    this.firstStep = false,
    this.todayStatus = 'no_routine',
    this.masteredTakhtis = const [],
    this.week = const [],
  });
  final int totalStars;
  final int currentStreak;
  final int bestStreak;
  final bool hasActiveRoutine;
  final bool todayEffortEarned;
  final bool firstStep;
  final String todayStatus;
  final List<int> masteredTakhtis;
  final List<LearnerStudyDay> week;
  bool get consistentLearner => bestStreak >= 5;

  factory LearnerRewardsSummary.fromJson(
    Map<String, dynamic> json, {
    List<LearnerStudyDay> week = const [],
  }) => LearnerRewardsSummary(
    week: week,
    totalStars: (json['total_stars'] as num? ?? 0).toInt(),
    currentStreak: (json['current_streak'] as num? ?? 0).toInt(),
    bestStreak: (json['best_streak'] as num? ?? 0).toInt(),
    hasActiveRoutine: json['has_active_routine'] == true,
    todayEffortEarned: json['today_effort_earned'] == true,
    firstStep: json['first_step'] == true,
    todayStatus: json['today_status']?.toString() ?? 'no_routine',
    masteredTakhtis: [
      for (final n in json['mastered_takhtis'] as List? ?? [])
        (n as num).toInt(),
    ],
  );

  String get streakLabel => hasActiveRoutine
      ? '$currentStreak planned-day streak'
      : todayStatus == 'starts_tomorrow'
      ? 'Routine starts tomorrow'
      : 'Set a study routine';
  String get todayLabel => switch (todayStatus) {
    'practiced' => 'Today’s practice is complete.',
    'pending' =>
      'Practise today to continue your streak. Today stays pending until midnight.',
    'day_off' =>
      'No study is scheduled today. Rest days do not add to or reset your streak.',
    'starts_tomorrow' => 'Your study routine starts counting tomorrow.',
    _ => 'Set an active study routine to start a planned-day streak.',
  };
}
