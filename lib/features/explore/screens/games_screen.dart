import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/explore_store.dart';
import '../../../shared/index.dart';
import '../games/picture_puzzle_screen.dart';
import '../games/runner_game_screen.dart';
import 'explore_widgets.dart';

class GamesScreen extends ConsumerWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ExplorePage(
    title: 'Games',
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('A little adventure', style: AppTextStyles.headlineSmall(context)),
        const SizedBox(height: 8),
        const Text(
          'A quick run or a quiet puzzle. Choose how you want to play.',
        ),
        const SizedBox(height: 24),
        _GameCard(
          title: 'Masjid Dash',
          description:
              'Collect stars, find rooftop paths and race to the masjid through five neighbourhoods.',
          detail: '5 levels · Daily challenge',
          asset: 'assets/explore/games/runner-preview.webp',
          tint: const Color(0xFFE3F1EA),
          action: 'Open runner',
          onPressed: () => openExplore(
            context,
            RunnerGameScreen(playerId: ref.read(exploreStoreProvider).parentId),
          ),
        ),
        const SizedBox(height: 16),
        _GameCard(
          title: 'Sliding Puzzle',
          description:
              'Slide nearby tiles into the empty space to put the picture together.',
          detail: '15 tiles · 5 pictures',
          asset: 'assets/explore/games/puzzles/puzzle-mosque.webp',
          tint: Colors.white,
          action: 'Open puzzle',
          onPressed: () => openExplore(context, const PicturePuzzleScreen()),
        ),
        const SizedBox(height: 18),
        Text(
          'Both games work offline. Take a break whenever you like.',
          style: AppTextStyles.bodySmall(context),
        ),
      ],
    ),
  );
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.title,
    required this.description,
    required this.detail,
    required this.asset,
    required this.tint,
    required this.action,
    required this.onPressed,
  });
  final String title, description, detail, asset, action;
  final Color tint;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: tint,
    borderRadius: BorderRadius.circular(22),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, bounds) {
              final vertical =
                  bounds.maxWidth < 280 ||
                  MediaQuery.textScalerOf(context).scale(1) >= 1.4;
              final art = ExcludeSemantics(
                child: Image.asset(
                  asset,
                  width: 110,
                  height: 116,
                  fit: BoxFit.contain,
                  cacheWidth: 384,
                ),
              );
              final text = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.titleLarge(
                      context,
                    ).copyWith(color: AppColors.primaryDark),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    detail,
                    style: AppTextStyles.labelLarge(
                      context,
                    ).copyWith(color: AppColors.primary),
                  ),
                  const SizedBox(height: 10),
                  Text(description),
                ],
              );
              return vertical
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(child: art),
                        const SizedBox(height: 14),
                        text,
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: text),
                        const SizedBox(width: 14),
                        art,
                      ],
                    );
            },
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(action),
          ),
        ],
      ),
    ),
  );
}
