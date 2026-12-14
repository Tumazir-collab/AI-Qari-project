import 'qaida_reading_reference.dart';
import 'completion_celebration.dart';
import 'qaida_roman_reading.dart';
import '../../family/models/learner_rewards_summary.dart';
import '../../family/models/child_profile.dart';
import '../../../shared/theme/qaida_huruf_colors.dart';
import 'lesson_launch.dart';
import 'qaida_lesson_item.dart';
import 'qaida_curriculum.dart';
import 'qari_guide.dart';
import 'pronunciation_result.dart';
import 'lesson_session.dart';

enum QaidaPracticeItemStatus {
  locked,
  scheduledNext,
  current,
  completed,
  skipped,
}

class QaidaPracticeItem {
  const QaidaPracticeItem({
    required this.id,
    required this.lessonId,
    required this.takhtiNumber,
    required this.arabicText,
    required this.orderIndex,
    required this.status,
    this.hurufColorGroup = QaidaColorGroup.black,
    this.transliteration,
    this.audioUrl,
    this.feedbackStatus,
    this.score,
    this.developerUnlocked = false,
    this.referenceOverride,
  });

  final String id;
  final String lessonId;
  final int takhtiNumber;
  final String arabicText;
  final int orderIndex;
  final QaidaPracticeItemStatus status;
  final QaidaColorGroup hurufColorGroup;
  final String? transliteration;
  final String? audioUrl;
  final String? feedbackStatus;
  final double? score;
  final bool developerUnlocked;
  final String? referenceOverride;

  bool get isDevelopmentUnlocked =>
      developerUnlocked &&
      takhtiNumber >= 1 &&
      takhtiNumber <= maxCatalogTakhti;

  bool get isClickable =>
      isDevelopmentUnlocked ||
      status == QaidaPracticeItemStatus.current ||
      status == QaidaPracticeItemStatus.skipped ||
      status == QaidaPracticeItemStatus.completed;

  bool get isRevision => status == QaidaPracticeItemStatus.completed;

  String get spokenReference =>
      referenceOverride ??
      QaidaReadingReference.spoken(arabicText, takhtiNumber);

  String get referenceAudioText =>
      QaidaReadingReference.spoken(arabicText, takhtiNumber, forAudio: true);

  String get displayLabel {
    if (QaidaReadingReference.namesLetters(takhtiNumber)) {
      final names = QaidaReadingReference.letterLabel(arabicText, takhtiNumber);
      if (names != null) return names;
    }
    final candidate = transliteration?.trim() ?? '';
    final suppliedRoman =
        candidate.isNotEmpty &&
        !_looksLikeInternalIdentifier(candidate, id) &&
        !RegExp(r'[\u0600-\u06FF]').hasMatch(candidate);
    if (suppliedRoman && (takhtiNumber < 4 || takhtiNumber == 9)) {
      return candidate;
    }
    final reading = QaidaRomanReading.forItem(spokenReference, takhtiNumber);
    if (reading != null) return reading;
    if (suppliedRoman) return candidate;
    if (takhtiNumber >= 4 && takhtiNumber <= 10) {
      return 'Roman reading needs review';
    }
    return _mappedLetterLabel(arabicText) ?? arabicText;
  }

  QaidaPracticeItem copyWith({
    QaidaPracticeItemStatus? status,
    String? feedbackStatus,
    double? score,
    bool? developerUnlocked,
    String? referenceOverride,
  }) {
    return QaidaPracticeItem(
      id: id,
      lessonId: lessonId,
      takhtiNumber: takhtiNumber,
      arabicText: arabicText,
      orderIndex: orderIndex,
      status: status ?? this.status,
      hurufColorGroup: hurufColorGroup,
      transliteration: transliteration,
      audioUrl: audioUrl,
      feedbackStatus: feedbackStatus ?? this.feedbackStatus,
      score: score ?? this.score,
      developerUnlocked: developerUnlocked ?? this.developerUnlocked,
      referenceOverride: referenceOverride ?? this.referenceOverride,
    );
  }

  static List<QaidaPracticeItem> fromLessonItem({
    required QaidaLessonItem item,
    required int currentIndex,
    List<String> scheduledItemIds = const [],
    List<String> completedItemIds = const [],
    String? currentItemId,
  }) {
    return fromTakhtiLessonItems(
      items: [item],
      currentIndex: currentIndex,
      scheduledItemIds: scheduledItemIds,
      completedItemIds: completedItemIds,
      currentItemId: currentItemId,
    );
  }

  static final _spaces = RegExp(r'\s+');
  static final _separators = RegExp(r'[\s,]+');
  static final _coordinates = RegExp(r'r\d+_c\d+', caseSensitive: false);
  static final _marks = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]',
  );

  static List<String> _parts(String text, RegExp separator) => text
      .split(separator)
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList();

  static List<QaidaPracticeItem> fromTakhtiLessonItems({
    required List<QaidaLessonItem> items,
    required int currentIndex,
    List<String> scheduledItemIds = const [],
    List<String> completedItemIds = const [],
    String? currentItemId,
    List<String> skippedWordIds = const [],
    bool developerUnlocked = false,
  }) {
    // A completed word wins over a skip, even if it is still in the queue.
    final queue = <String, QaidaPracticeItemStatus>{
      for (final id in scheduledItemIds)
        id: QaidaPracticeItemStatus.scheduledNext,
      if (currentItemId != null) currentItemId: QaidaPracticeItemStatus.current,
      for (final id in completedItemIds) id: QaidaPracticeItemStatus.completed,
    };
    final skipped = skippedWordIds.isEmpty
        ? const <String>{}
        : skippedWordIds.toSet();
    final result = <QaidaPracticeItem>[];

    QaidaPracticeItemStatus status(String id) {
      if (skipped.contains(id) &&
          queue[id] != QaidaPracticeItemStatus.completed) {
        return QaidaPracticeItemStatus.skipped;
      }
      if (queue.isNotEmpty) return queue[id] ?? QaidaPracticeItemStatus.locked;
      if (result.length < currentIndex) {
        return QaidaPracticeItemStatus.completed;
      }
      return result.length == currentIndex
          ? QaidaPracticeItemStatus.current
          : QaidaPracticeItemStatus.locked;
    }

    for (final item in items) {
      final text = item.arabicText;
      final trimmed = text.trim();
      final values = item.readAsUnit || trimmed.isEmpty
          ? [text]
          : _spaces.hasMatch(trimmed)
          ? _parts(trimmed, _spaces)
          : [trimmed];
      final reading = item.transliteration?.trim() ?? '';
      final useWhole =
          values.length == 1 &&
          reading.isNotEmpty &&
          !_looksLikeInternalIdentifier(reading, item.id);
      final parts =
          useWhole || reading.isEmpty || !_separators.hasMatch(reading)
          ? const <String>[]
          : _parts(reading, _separators);
      for (final (index, value) in values.indexed) {
        final id = '${item.id}-$index';
        final part = parts.length == values.length ? parts[index] : null;
        final label = useWhole
            ? reading
            : part != null && !_looksLikeInternalIdentifier(part, item.id)
            ? part
            : _mappedLetterLabel(value) ?? value;
        result.add(
          QaidaPracticeItem(
            id: id,
            lessonId: item.id,
            takhtiNumber: item.takhtiNumber,
            arabicText: value,
            hurufColorGroup: item.hurufColorGroup,
            transliteration: label,
            orderIndex: result.length,
            status: status(id),
            developerUnlocked: developerUnlocked,
          ),
        );
      }
    }
    return result;
  }

  static String? _mappedLetterLabel(String value) {
    return _sampleLetterLabels[value.replaceAll(_marks, '')];
  }

  static bool _looksLikeInternalIdentifier(String value, String itemId) {
    return value == itemId ||
        value.contains('/') ||
        value.contains('_page_') ||
        _coordinates.hasMatch(value);
  }

  static const Map<String, String> _sampleLetterLabels = {
    'ا': 'alif',
    'ب': 'baa',
    'ت': 'taa',
    'ث': 'thaa',
    'ج': 'jeem',
    'ح': 'haa',
    'خ': 'khaa',
    'د': 'daal',
    'ذ': 'dhaal',
    'ر': 'raa',
    'ز': 'zaa',
    'س': 'seen',
    'ش': 'sheen',
    'ص': 'saad',
    'ض': 'daad',
    'ط': 'taw',
    'ظ': 'thaw',
    'ع': 'aiyn',
    'غ': 'ghaiyn',
    'ف': 'faa',
    'ق': 'qof',
    'ك': 'kaf',
    'ل': 'laam',
    'م': 'meem',
    'ن': 'noon',
    'ه': 'haa',
    'و': 'wow',
    'ي': 'yaa',
    'ی': 'yaa',
  };
}

enum PracticePurpose { lesson, revision, modelReview, skippedRetry }

class FocusedPracticeLaunch {
  const FocusedPracticeLaunch({
    required this.lessonLaunch,
    required this.practiceItems,
    required this.selectedIndex,
    required this.currentIndex,
    required this.childName,
    required this.learningPace,
    required this.qariGuide,
    required this.masteryThreshold,
    required this.maxAttempts,
    this.purpose = PracticePurpose.lesson,
    this.voiceSessionId,
  });

  final LessonLaunch lessonLaunch;
  final List<QaidaPracticeItem> practiceItems;
  final int selectedIndex;
  final int currentIndex;
  final String childName;
  final LearningPace learningPace;
  final QariGuide qariGuide;
  final int masteryThreshold;
  final int maxAttempts;
  final PracticePurpose purpose;
  final String? voiceSessionId;

  QaidaPracticeItem get selectedItem => practiceItems[selectedIndex];

  FocusedPracticeLaunch? nextInSession(LessonSession session) {
    if (purpose != PracticePurpose.lesson ||
        isRevision ||
        session.id != voiceSessionId ||
        session.currentItemId == null) {
      return null;
    }
    final index = practiceItems.indexWhere(
      (item) => item.id == session.currentItemId,
    );
    if (index < 0 || index == selectedIndex) return null;
    final statuses = <String, QaidaPracticeItemStatus>{
      for (final id in session.scheduledItemIds)
        id: QaidaPracticeItemStatus.scheduledNext,
      for (final id in session.skippedItemIds)
        id: QaidaPracticeItemStatus.skipped,
      for (final id in session.completedItemIds)
        id: QaidaPracticeItemStatus.completed,
      session.currentItemId!: QaidaPracticeItemStatus.current,
    };
    return FocusedPracticeLaunch(
      lessonLaunch: lessonLaunch,
      voiceSessionId: session.id,
      practiceItems: [
        for (final item in practiceItems)
          item.copyWith(
            status: statuses[item.id] ?? QaidaPracticeItemStatus.locked,
          ),
      ],
      selectedIndex: index,
      currentIndex: index,
      childName: childName,
      learningPace: learningPace,
      qariGuide: qariGuide,
      masteryThreshold: masteryThreshold,
      maxAttempts: maxAttempts,
    );
  }

  bool get isRevision =>
      purpose == PracticePurpose.revision ||
      (purpose != PracticePurpose.modelReview && selectedItem.isRevision);
}

class PracticeVisitAttempts {
  PracticeVisitAttempts({required this.maxAttempts}) : assert(maxAttempts > 0);

  final int maxAttempts;
  int assessedAttempts = 0;
  bool passed = false;

  bool get canAssess => !passed && assessedAttempts < maxAttempts;
  bool get limitReached => !passed && assessedAttempts >= maxAttempts;

  final Set<String> _resultIds = {};

  void recordAssessment({
    required bool passed,
    String? resultId,
    bool countsTowardLimit = true,
  }) {
    if (resultId != null && !_resultIds.add(resultId)) return;
    if (!countsTowardLimit) return;
    if (!canAssess) {
      throw StateError('This practice visit cannot accept another assessment.');
    }
    assessedAttempts += 1;
    this.passed = passed;
  }
}

class FocusedPracticeOutcome {
  const FocusedPracticeOutcome({
    required this.completed,
    this.result,
    this.skipped = false,
    this.session,
  });

  final bool completed;
  final PronunciationResult? result;
  final bool skipped;
  final LessonSession? session;
}

class TakhtiCompletionLaunch {
  const TakhtiCompletionLaunch({
    required this.lessonLaunch,
    required this.childName,
    required this.qariGuide,
    required this.completedItems,
    required this.totalItems,
    required this.totalAttempts,
    this.averageScore,
    this.weakLetters = const [],
    this.newReward,
    this.celebration,
  });

  final LessonLaunch lessonLaunch;
  final String childName;
  final QariGuide qariGuide;
  final int completedItems;
  final int totalItems;
  final int? totalAttempts;
  final double? averageScore;
  final List<String> weakLetters;

  final LearnerRewardGrant? newReward;
  final CompletionCelebration? celebration;

  int get takhtiNumber => lessonLaunch.takhtiNumber;
}

class TodayLessonCompletedLaunch {
  const TodayLessonCompletedLaunch({
    required this.lessonLaunch,
    required this.childName,
    required this.qariGuide,
    required this.completedScheduledItems,
    required this.totalScheduledItems,
    required this.retryCount,
    required this.todayItemIds,
    this.averageScore,
    this.celebration,
    this.skippedItems = 0,
  });

  final LessonLaunch lessonLaunch;
  final String childName;
  final QariGuide qariGuide;
  final int completedScheduledItems;
  final int totalScheduledItems;
  final double? averageScore;
  final int? retryCount;
  final List<String> todayItemIds;
  final CompletionCelebration? celebration;
  final int skippedItems;
}
