import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/index.dart';
import '../view_models/family_view_models.dart';

class LearnerChooser extends ConsumerWidget {
  const LearnerChooser({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(familyDashboardProvider).value;
    final child = state?.selectedChild;
    if (state == null || child == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Material(
        color: AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: Colors.white,
            child: Text(child.displayName.characters.firstOrNull ?? '?'),
          ),
          title: Text(
            child.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleMedium(context),
          ),
          subtitle: MediaQuery.sizeOf(context).height < 500
              ? null
              : Text('Takhti ${child.currentTakhti}'),
          trailing: state.children.length > 1
              ? const Icon(Icons.swap_horiz_rounded)
              : null,
          onTap: state.children.length > 1
              ? () async {
                  final id = await showModalBottomSheet<String>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    useSafeArea: true,
                    builder: (context) => FractionallySizedBox(
                      heightFactor: .65,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                            child: Text(
                              'Choose a learner',
                              style: AppTextStyles.titleLarge(context),
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              children: [
                                for (final learner in state.children)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Material(
                                      color: learner.id == child.id
                                          ? AppColors.primaryContainer
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      child: ListTile(
                                        selected: learner.id == child.id,
                                        leading: CircleAvatar(
                                          child: Text(
                                            learner
                                                    .displayName
                                                    .characters
                                                    .firstOrNull ??
                                                '?',
                                          ),
                                        ),
                                        title: Text(learner.displayName),
                                        subtitle: Text(
                                          'Takhti ${learner.currentTakhti}',
                                        ),
                                        trailing: Icon(
                                          learner.id == child.id
                                              ? Icons.check_circle_rounded
                                              : Icons.circle_outlined,
                                        ),
                                        onTap: () =>
                                            Navigator.pop(context, learner.id),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                  if (id != null && context.mounted) {
                    ref.read(familyDashboardProvider.notifier).selectChild(id);
                  }
                }
              : null,
        ),
      ),
    );
  }
}
