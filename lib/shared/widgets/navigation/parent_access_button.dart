import 'package:flutter/material.dart';
import '../buttons/hold_action.dart';
import '../../theme/index.dart';

/// Guards against accidental mode switches only.
class ParentAccessButton extends HoldAction {
  const ParentAccessButton({
    required this.onAuthorized,
    super.label = 'For parents',
    this.outlined = true,
    this.compact = true,
    super.key,
  }) : super(
         tooltip: 'Parent area · hold for 2 seconds',
         title: 'Open the parent area?',
         message: 'This area is for a parent to manage learners and routines.',
         confirmLabel: 'Continue as parent',
       );
  final VoidCallback onAuthorized;
  final bool outlined;
  final bool compact;
  static Future<bool> confirm(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('For parents'),
          content: const Text(
            'A parent can help with learning settings and routines.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep learning'),
            ),
            ParentAccessButton(
              onAuthorized: () => Navigator.pop(dialogContext, true),
              label: 'Hold for 2 seconds',
              compact: false,
            ),
          ],
        ),
      ) ??
      false;

  @override
  State<ParentAccessButton> createState() =>
      HoldActionState<ParentAccessButton>();
  @override
  VoidCallback get onActivate => onAuthorized;
  @override
  EdgeInsets get padding =>
      EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: 8);
  @override
  Color get background =>
      outlined ? AppColors.primaryContainer : Colors.transparent;
  @override
  Widget buildIndicator(BuildContext context, double progress) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (compact) ...[
        const Text(
          'Parent',
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Text(
          'Hold 2s',
          style: TextStyle(color: AppColors.textBody, fontSize: 10),
        ),
      ] else
        Text(
          label,
          style: const TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w500,
          ),
        ),
      if (progress > 0)
        SizedBox(
          width: compact ? 40 : 80,
          height: compact ? 2 : null,
          child: LinearProgressIndicator(
            value: progress,
            semanticsLabel: compact ? null : 'Opening parent area',
          ),
        ),
    ],
  );
}
