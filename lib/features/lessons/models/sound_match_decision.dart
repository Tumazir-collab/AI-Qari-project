class SoundMatchDecision {
  const SoundMatchDecision(this.score);

  static SoundMatchDecision? fromJson(Object? value) {
    if (value is! Map || value['status'] != 'ok') {
      return null;
    }
    final score = value['score'];
    if (score is! num || !score.isFinite || score < 0 || score > 100) {
      return null;
    }
    final fromOpenAi =
        value['provider'] == 'openai_decisions' &&
        value['model'] == 'gpt-6-luna' &&
        value['rubric'] == 'qaida-phonetic-match-v1';
    if (!fromOpenAi) return null;
    return SoundMatchDecision(score.toDouble());
  }

  final double score;
  bool get passed => score >= 70;
  bool get isYellow => score >= 50 && score < 70;
  String get label =>
      '${score.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%';
}
