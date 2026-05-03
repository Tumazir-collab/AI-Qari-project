import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/index.dart';
import '../../family/view_models/family_view_models.dart';
import '../models/lesson_launch.dart';
import '../models/qaida_lesson_item.dart';
import '../view_models/lesson_view_models.dart';

class LessonContentScreen extends ConsumerStatefulWidget {
  const LessonContentScreen({required this.launch, super.key});

  final LessonLaunch launch;

  @override
  ConsumerState<LessonContentScreen> createState() =>
      _LessonContentScreenState();
}

class _LessonContentScreenState extends ConsumerState<LessonContentScreen> {
  int _index = 0;
  int _replayTick = 0;
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _replayCurrentItem() {
    setState(() => _replayTick += 1);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preparation = ref.watch(lessonPreparationProvider(widget.launch));
    final strings = ref.watch(appStringsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Qaida lesson')),
      body: preparation.when(
        loading: () => const AppCenteredLoading(),
        error: (error, _) => AppErrorState(
          message: error.toString(),
          onRetry: () => ref
              .read(lessonPreparationProvider(widget.launch).notifier)
              .refresh(),
        ),
        data: (state) {
          final items = state.lessonItems;
          if (items.isEmpty) {
            return AppEmptyMessage(
              message:
                  '${state.takhti.title} does not have active lesson content yet.',
              icon: Icons.menu_book_outlined,
            );
          }

          final index = _index.clamp(0, items.length - 1).toInt();
          final item = items[index];

          return ListView(
            controller: _scrollController,
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            children: [
              AppSectionHeaderBlock(
                title: state.takhti.title,
                subtitle:
                    'Item ${index + 1} of ${items.length} - ${item.itemType.label}',
              ),
              const SizedBox(height: AppSpacing.md),
              LinearProgressIndicator(
                value: (index + 1) / items.length,
                color: AppColors.primary,
                backgroundColor: AppColors.neutral200,
              ),
              const SizedBox(height: AppSpacing.lg),
              _LessonItemCard(
                key: ValueKey('lesson_${index}_$_replayTick'),
                item: item,
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Previous',
                      onPressed: index == 0
                          ? null
                          : () => setState(() => _index = index - 1),
                      iconData: Icons.chevron_left_rounded,
                      variant: AppButtonVariant.outlined,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: strings.text('replay'),
                      onPressed: _replayCurrentItem,
                      iconData: Icons.replay_rounded,
                      variant: AppButtonVariant.outlined,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Next',
                      onPressed: index == items.length - 1
                          ? null
                          : () => setState(() => _index = index + 1),
                      iconData: Icons.chevron_right_rounded,
                      variant: AppButtonVariant.filled,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Practice starts in next module',
                onPressed: null,
                iconData: Icons.mic_none_outlined,
                variant: AppButtonVariant.filledTonal,
                fullWidth: true,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LessonItemCard extends StatelessWidget {
  const _LessonItemCard({required this.item, super.key});

  final QaidaLessonItem item;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.cardPaddingLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              item.arabicText,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.6,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (item.transliteration != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              item.transliteration!,
              textAlign: TextAlign.center,
              style: AppTextStyles.titleMedium(context),
            ),
          ],
          if (item.instruction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              item.instruction!,
              style: AppTextStyles.bodyLarge(context).copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (item.hintText != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              item.hintText!,
              style: AppTextStyles.mutedText(context),
            ),
          ],
        ],
      ),
    );
  }
}
