import 'package:flutter/material.dart';
import '../../theme/index.dart';

class SettingStepper extends StatelessWidget {
  const SettingStepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step = 1,
    this.unit = '',
    this.enabled = true,
    super.key,
  });
  final String label, unit;
  final int value, min, max, step;
  final bool enabled;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.titleMedium(context)),
        const SizedBox(height: 10),
        Row(
          children: [
            IconButton.filledTonal(
              tooltip: 'Decrease $label',
              onPressed: enabled && value > min
                  ? () => onChanged((value - step).clamp(min, max))
                  : null,
              icon: const Icon(Icons.remove_rounded),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '$value${unit.isEmpty ? '' : ' $unit'}',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.titleMedium(context),
                ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Increase $label',
              onPressed: enabled && value < max
                  ? () => onChanged((value + step).clamp(min, max))
                  : null,
              icon: const Icon(Icons.add_rounded),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
          ],
        ),
      ],
    ),
  );
}
