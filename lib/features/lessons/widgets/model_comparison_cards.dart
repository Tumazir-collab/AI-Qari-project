import 'package:flutter/material.dart';
import '../../../shared/index.dart';
import '../models/pronunciation_result.dart';
import '../models/sound_match_decision.dart';

class ModelComparisonCards extends StatelessWidget {
  const ModelComparisonCards({
    required this.result,
    this.onRetry,
    this.checking = false,
    this.completionEnabled = false,
    this.showComparison = false,
    this.attemptsToPass,
    this.embedded = false,
    super.key,
  }) : _overrideResult = null;

  ModelComparisonCards.saved({
    required PronunciationResult assessment,
    required this.showComparison,
    this.attemptsToPass,
    this.embedded = false,
    super.key,
  }) : result = assessment.modelDetails,
       _overrideResult = assessment.isReviewed || assessment.isReferenceAccepted
           ? assessment
           : null,
       checking = false,
       completionEnabled = true,
       onRetry = null;

  final PronunciationResult? _overrideResult;
  final Map<String, dynamic> result;
  final VoidCallback? onRetry;
  final bool checking, completionEnabled, showComparison;
  final int? attemptsToPass;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final rawZip = result['zipformer'];
    final zip = rawZip is Map
        ? Map<String, dynamic>.from(rawZip)
        : <String, dynamic>{'status': 'unavailable'};
    final target =
        (result['expected_phonemes'] ?? zip['expected_phonemes'] ?? '')
            .toString()
            .trim();
    final unavailable =
        [result, zip].any(
          (data) =>
              data['error'] != null ||
              data['status'] == 'unavailable' ||
              data['status'] == 'error',
        ) ||
        result['decision'] is Map &&
            (result['decision'] as Map)['status'] == 'unavailable';
    final exactMatch = [result, zip].any(
      (data) =>
          (data['status'] == 'ok' ||
              (identical(data, result) && !data.containsKey('status'))) &&
          data['error'] == null &&
          data['verdict'] == 'match' &&
          (data['expected_phonemes']?.toString().trim().isNotEmpty ?? false) &&
          data['observed_phonemes'] == data['expected_phonemes'] &&
          data['differences'] is List &&
          (data['differences'] as List).isEmpty,
    );
    final decision =
        SoundMatchDecision.fromJson(result['decision']) ??
        (result['decision'] == null && exactMatch
            ? const SoundMatchDecision(100)
            : null);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_overrideResult case final reviewed?) ...[
          Text(
            reviewed.primaryScoreLabel,
            style: AppTextStyles.titleLarge(context),
          ),
          Text(reviewed.feedback),
          if (decision != null) Text('Original model score: ${decision.label}'),
          const SizedBox(height: 16),
        ] else if (embedded && decision != null) ...[
          _decisionReading(context, decision),
          const SizedBox(height: 16),
        ],
        if (target.isNotEmpty) ...[
          _reading(context, 'Word', target, null),
          const Divider(height: 16),
        ],
        if (showComparison) ...[
          _modelReading(context, 'Muaalem', result),
          const SizedBox(height: 8),
          _modelReading(context, 'Zipformer', zip),
        ],
        if (_overrideResult == null && !embedded && decision != null) ...[
          const Divider(height: 24),
          _decisionReading(context, decision),
        ] else if (_overrideResult == null &&
            decision == null &&
            result['decision'] is Map &&
            (result['decision'] as Map)['status'] == 'unavailable') ...[
          const Divider(height: 24),
          _reading(context, 'Sound match', 'Not available', 'unavailable'),
        ] else if (_overrideResult == null &&
            decision == null &&
            !showComparison) ...[
          _reading(context, 'Sound match', 'Not available', 'unavailable'),
        ],
        if (embedded)
          ExpansionTile(
            key: const ValueKey('recording-details'),
            tilePadding: EdgeInsets.zero,
            title: Text(
              'Recording details',
              style: AppTextStyles.bodyMedium(context),
            ),
            childrenPadding: const EdgeInsets.only(bottom: 12),
            children: [_noiseReading(context)],
          )
        else ...[
          const Divider(height: 24),
          _noiseReading(context),
        ],
        if (checking)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),
        if (unavailable && onRetry != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: checking ? null : onRetry,
              child: const Text('Try again'),
            ),
          ),
      ],
    );
    if (embedded) {
      return KeyedSubtree(
        key: const ValueKey('model-comparison-card'),
        child: content,
      );
    }
    return AppCard(
      key: const ValueKey('model-comparison-card'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: content,
    );
  }

  Widget _noiseReading(BuildContext context) {
    final noise = result['noise_analysis'];
    final rawScore = noise is Map ? noise['noise_score'] : null;
    final score =
        noise is Map &&
            noise['status'] == 'ok' &&
            const [
              'webrtc-vad-dsp-v1',
              'gemini-audio-v1',
            ].contains(noise['method']) &&
            rawScore is num &&
            rawScore.isFinite &&
            rawScore >= 0 &&
            rawScore <= 100
        ? rawScore.round()
        : null;
    final message = noise is Map && noise['status'] == 'insufficient_audio'
        ? noise['reason'] == 'not_enough_speech'
              ? 'Not enough clear speech to check background noise.'
              : 'Not enough background audio. Leave a short pause before or after reading.'
        : noise == null
        ? 'Not measured for this recording.'
        : 'Noise could not be checked for this recording.';
    final description = noise is Map && noise['description'] is String
        ? (noise['description'] as String).trim()
        : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              'Background noise',
              style: AppTextStyles.bodyMedium(
                context,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              score == null ? 'Not available' : '$score%',
              key: const ValueKey('background-noise-score'),
              style: AppTextStyles.bodyMedium(context),
            ),
          ],
        ),
        if (score == null) ...[
          const SizedBox(height: 4),
          Text(message, style: AppTextStyles.bodySmall(context)),
        ] else if (description.isNotEmpty && description.length <= 100) ...[
          const SizedBox(height: 4),
          Text(description, style: AppTextStyles.bodyMedium(context)),
        ],
      ],
    );
  }

  Widget _decisionReading(BuildContext context, SoundMatchDecision decision) {
    final background = decision.passed
        ? AppColors.successContainer
        : decision.isYellow
        ? AppColors.secondaryLight
        : AppColors.errorContainer;
    final foreground = decision.passed
        ? AppColors.primaryDark
        : decision.isYellow
        ? AppColors.secondaryDark
        : const Color(0xFF9F2626);
    final status = decision.passed
        ? completionEnabled
              ? 'Ready to continue'
              : 'Close sound match'
        : 'Practise again';
    final attemptsLabel =
        decision.passed && completionEnabled && (attemptsToPass ?? 0) > 0
        ? 'Passed in $attemptsToPass ${attemptsToPass == 1 ? 'attempt' : 'attempts'}'
        : null;
    return Semantics(
      label:
          'Sound-match estimate ${decision.label}. $status${attemptsLabel == null ? '' : '. $attemptsLabel'}',
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('sound-match-score'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sound match',
              style: AppTextStyles.bodyMedium(
                context,
              ).copyWith(color: foreground, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: AppColors.surfaceLight,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          key: const ValueKey('sound-match-bar-fill'),
                          widthFactor: decision.score / 100,
                          heightFactor: 1,
                          child: ColoredBox(color: foreground),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: background,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          decision.label,
                          style: AppTextStyles.titleLarge(context).copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              status,
              style: AppTextStyles.bodySmall(
                context,
              ).copyWith(color: foreground),
            ),
            if (attemptsLabel != null)
              Text(
                attemptsLabel,
                style: AppTextStyles.bodySmall(
                  context,
                ).copyWith(color: foreground),
              ),
          ],
        ),
      ),
    );
  }

  Widget _modelReading(
    BuildContext context,
    String name,
    Map<String, dynamic> data,
  ) {
    final unavailable =
        data['error'] != null ||
        data['status'] == 'unavailable' ||
        data['status'] == 'error';
    final heard = data['observed_phonemes']?.toString().trim() ?? '';
    final verdict = data['verdict'];
    return _reading(
      context,
      name,
      unavailable
          ? 'Not available'
          : heard.isEmpty
          ? 'No clear sounds recognized'
          : heard,
      unavailable ? 'unavailable' : verdict?.toString(),
    );
  }

  Widget _reading(
    BuildContext context,
    String label,
    String text,
    String? verdict,
  ) {
    final arabic = RegExp(r'[\u0600-\u06ff]').hasMatch(text);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: (88 * MediaQuery.textScalerOf(context).scale(1)).clamp(
            88,
            170,
          ),
          child: Text(
            label,
            style: AppTextStyles.bodyMedium(
              context,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SelectableText(
            text,
            textDirection: arabic
                ? TextDirection.rtl
                : Directionality.of(context),
            style: arabic
                ? const TextStyle(fontFamily: 'NotoNaskhArabic', fontSize: 26)
                : AppTextStyles.bodyMedium(context),
          ),
        ),
        if (verdict != null) ...[
          const SizedBox(width: 8),
          Icon(
            verdict == 'match'
                ? Icons.check_circle_outline_rounded
                : verdict == 'different'
                ? Icons.refresh_rounded
                : Icons.help_outline_rounded,
            size: 20,
            color: verdict == 'match' ? AppColors.primary : AppColors.textBody,
            semanticLabel: verdict == 'match'
                ? 'Sounds match'
                : verdict == 'different'
                ? 'Practise again'
                : 'Not assessed',
          ),
        ],
      ],
    );
  }
}
