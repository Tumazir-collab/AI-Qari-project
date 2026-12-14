import '../../family/models/learner_rewards_summary.dart';
import 'package:flutter/material.dart';

import '../../../shared/index.dart';
import '../models/pronunciation_result.dart';
import '../models/qari_guide.dart';

class PracticeSuccessCelebrationDialog extends StatefulWidget {
  const PracticeSuccessCelebrationDialog({
    required this.childName,
    required this.qariGuide,
    required this.hasNextWord,
    this.result,
    this.animate = true,
    super.key,
  });

  final String childName;
  final QariGuide qariGuide;
  final bool hasNextWord;
  final PronunciationResult? result;
  final bool animate;

  static Future<void> show({
    required BuildContext context,
    required String childName,
    required QariGuide qariGuide,
    required bool hasNextWord,
    PronunciationResult? result,
    bool animate = true,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PracticeSuccessCelebrationDialog(
        childName: childName,
        qariGuide: qariGuide,
        hasNextWord: hasNextWord,
        result: result,
        animate: animate,
      ),
    );
  }

  @override
  State<PracticeSuccessCelebrationDialog> createState() =>
      _PracticeSuccessCelebrationDialogState();
}

class _PracticeSuccessCelebrationDialogState
    extends State<PracticeSuccessCelebrationDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _scale = CurvedAnimation(parent: _controller, curve: Curves.elasticOut);
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.animate || MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          color: AppColors.successContainer,
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
        child: FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: QariMascot(
                    mood: QariMascotMood.celebration,
                    height: 140,
                    width: 140,
                    animate: widget.animate,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Good job, ${widget.childName}!',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.headlineSmall(context),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'MashaAllah! You pronounced it well.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium(context),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: widget.hasNextWord ? 'Next word' : 'Finish lesson',
                  onPressed: () => Navigator.of(context).pop(),
                  iconData: widget.hasNextWord
                      ? Icons.arrow_forward_rounded
                      : Icons.flag_circle_outlined,
                  variant: AppButtonVariant.filled,
                  fullWidth: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EarnedStarsNotice extends StatelessWidget {
  const EarnedStarsNotice({
    required this.grant,
    this.animate = false,
    super.key,
  });
  final LearnerRewardGrant grant;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.of(context).disableAnimations || !animate;
    final message = grant.kind == 'daily_effort'
        ? '+1 effort star. Good effort, even when you need another try!'
        : '+${grant.stars} stars for mastering this Takhti!';
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : 0.94, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 360),
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: Semantics(
        liveRegion: animate,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: AppCard(
            backgroundColor: AppColors.successContainer,
            child: Row(
              children: [
                const Icon(Icons.star_rounded, color: AppColors.secondaryDark),
                const SizedBox(width: 8),
                Expanded(child: Text(message)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
