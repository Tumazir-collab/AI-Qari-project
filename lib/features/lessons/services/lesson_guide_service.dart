import '../../family/models/child_profile.dart';
import '../models/qari_guide.dart';

class LessonGuidePromptSet {
  const LessonGuidePromptSet({
    required this.greeting,
    required this.listenRead,
    required this.repeat,
    required this.parentCheck,
    required this.continuePrompt,
    required this.encouragement,
  });

  final String greeting;
  final String listenRead;
  final String repeat;
  final String parentCheck;
  final String continuePrompt;
  final String encouragement;

  String joinedForTests() {
    return [
      greeting,
      listenRead,
      repeat,
      parentCheck,
      continuePrompt,
      encouragement,
    ].join(' ');
  }
}

class LessonGuideService {
  const LessonGuideService();

  LessonGuidePromptSet promptsFor({
    required String childName,
    required LearningPace learningPace,
    required QariGuide guide,
    required int itemIndex,
    required int totalItems,
  }) {
    final safeName = childName.trim().isEmpty ? 'learner' : childName.trim();
    return LessonGuidePromptSet(
      greeting:
          'Assalam-o-Alaikum, $safeName. ${guide.name} is ready to guide today\'s lesson.',
      listenRead:
          'Look at the Qaida item, listen to your parent, then read it clearly.',
      repeat: _repeatPrompt(learningPace),
      parentCheck:
          'Parent check: confirm the sound is clear before moving ahead.',
      continuePrompt: itemIndex >= totalItems
          ? 'You reached the last item. Finish calmly with your parent.'
          : 'Continue when you and your parent are ready for the next item.',
      encouragement: _encouragement(learningPace),
    );
  }

  String preparationGreeting({
    required String childName,
    required QariGuide guide,
    required LearningPace learningPace,
  }) {
    final safeName = childName.trim().isEmpty ? 'learner' : childName.trim();
    return 'Assalam-o-Alaikum, $safeName. ${guide.name} will keep today\'s ${learningPace.label.toLowerCase()} lesson clear and friendly.';
  }

  String _repeatPrompt(LearningPace pace) {
    return switch (pace) {
      LearningPace.relaxed =>
        'Repeat slowly two times. A calm pace is perfect today.',
      LearningPace.standard =>
        'Repeat three times with a steady voice and short pauses.',
      LearningPace.accelerated =>
        'Repeat confidently, then try one smooth reading with your parent.',
    };
  }

  String _encouragement(LearningPace pace) {
    return switch (pace) {
      LearningPace.relaxed =>
        'Small careful steps still build strong Qaida reading.',
      LearningPace.standard => 'Good effort. Keep your eyes on the signs.',
      LearningPace.accelerated =>
        'Strong focus. Keep the reading clear, not rushed.',
    };
  }
}
