import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/app_navigation.dart';
import '../../../shared/index.dart';
import '../services/explore_catalog.dart';
import 'devotions_screen.dart';
import 'explore_library_screen.dart';
import 'explore_widgets.dart';
import 'prayer_screens.dart';
import 'quran_screen.dart';
import 'salah_screen.dart';
import 'games_screen.dart';

class ExploreQuickNavigation extends ConsumerWidget {
  const ExploreQuickNavigation({
    required this.title,
    this.rail = false,
    this.toolsButton = false,
    super.key,
  });
  final String title;
  final bool rail;
  final bool toolsButton;
  void _home(
    BuildContext context,
    WidgetRef ref,
    AppMainDestination destination,
  ) {
    ref.read(appDestinationProvider.notifier).select(destination);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _switch(BuildContext context, Widget page) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => page),
      (route) => route.isFirst,
    );
  }

  Future<void> _tools(BuildContext context, WidgetRef ref) async {
    await exploreAction(context, () async {
      final catalog = await ExploreCatalog.load();
      if (!context.mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheetContext) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Your Explore tools',
                style: AppTextStyles.titleLarge(context),
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _home(context, ref, AppMainDestination.explore);
                },
                icon: const Icon(Icons.dashboard_rounded),
                label: const Text('Explore overview'),
              ),
              const SizedBox(height: 8),
              for (final entry in <(String, IconData, Widget)>[
                (
                  'Quran',
                  Icons.menu_book_rounded,
                  QuranScreen(catalog: catalog),
                ),
                (
                  'Daily Duas',
                  Icons.volunteer_activism_outlined,
                  DevotionsScreen(catalog: catalog),
                ),
                (
                  'Adhkar & Tasbih',
                  Icons.grain_rounded,
                  DevotionsScreen(catalog: catalog, adhkar: true),
                ),
                (
                  'Salah Guide',
                  Icons.mosque_outlined,
                  SalahScreen(catalog: catalog),
                ),
                ('Prayer Times', Icons.schedule_rounded, const PrayerScreen()),
                ('Qibla', Icons.explore_outlined, const QiblaScreen()),
                ('Games', Icons.sports_esports_outlined, const GamesScreen()),
                (
                  'Saved',
                  Icons.bookmarks_outlined,
                  ExploreSavedScreen(catalog: catalog),
                ),
                (
                  'Downloads',
                  Icons.download_for_offline_outlined,
                  const ExploreDownloadsScreen(),
                ),
              ])
                ListTile(
                  minVerticalPadding: 14,
                  leading: Icon(entry.$2, color: AppColors.primary),
                  title: Text(entry.$1),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _switch(context, entry.$3);
                  },
                ),
            ],
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (toolsButton) {
      return IconButton(
        onPressed: () => _tools(context, ref),
        icon: const Icon(Icons.grid_view_rounded),
        tooltip: 'Explore tools',
      );
    }
    if (rail) {
      return AppMainNavigationRail(
        selectedDestination: AppMainDestination.explore,
        extended: MediaQuery.sizeOf(context).width >= 1180,
        onDestinationSelected: (destination) =>
            _home(context, ref, destination),
      );
    }
    return AppMainNavigationBar(
      key: const ValueKey('explore-quick-navigation'),
      selectedDestination: AppMainDestination.explore,
      onDestinationSelected: (destination) => _home(context, ref, destination),
    );
  }
}
