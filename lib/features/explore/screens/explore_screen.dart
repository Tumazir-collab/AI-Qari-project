import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/index.dart';
import '../services/explore_catalog.dart';
import '../services/explore_store.dart';
import '../services/explore_audio.dart';
import '../services/prayer_service.dart';
import 'explore_widgets.dart';
import 'explore_visuals.dart';
import 'quran_screen.dart';
import 'devotions_screen.dart';
import 'salah_screen.dart';
import 'prayer_screens.dart';
import 'explore_library_screen.dart';
import 'games_screen.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});
  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen>
    with WidgetsBindingObserver {
  late Future<ExploreCatalog> _catalog;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _catalog = _load();
    unawaited(ExploreDownloads.shared.load().catchError((Object _) {}));
  }

  Future<ExploreCatalog> _load() async {
    final parent = ref.read(exploreStoreProvider).parentId;
    if (parent != null) await PrayerService.selectParent(parent);
    return ExploreCatalog.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(exploreStoreProvider).sync());
      unawaited(_refreshPrayers());
    } else if (state == AppLifecycleState.paused) {
      unawaited(ref.read(exploreStoreProvider).sync(refresh: false));
    }
  }

  Future<void> _refreshPrayers() async {
    try {
      await PrayerService.schedule(await PrayerService.load());
    } catch (_) {
      // Leave existing reminders scheduled after a refresh failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(exploreStoreProvider, (previous, next) {
      if (previous?.parentId != next.parentId) {
        setState(() => _catalog = _load());
      }
    });
    final store = ref.watch(exploreStoreProvider);
    return FutureBuilder<ExploreCatalog>(
      future: _catalog,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: AppEmptyState(
              message:
                  'Explore could not be opened. Your saved items are still on this device.',
              actionLabel: 'Try again',
              onAction: () => setState(() => _catalog = _load()),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(semanticsLabel: 'Loading Explore'),
          );
        }
        final catalog = snapshot.data!;
        return Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                key: const PageStorageKey('explore-scroll'),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _home(context, catalog, store),
                    ),
                  ),
                ),
              ),
            ),
            const ExplorePlayerBar(),
          ],
        );
      },
    );
  }

  List<Widget> _home(
    BuildContext context,
    ExploreCatalog catalog,
    ExploreStore store,
  ) {
    final now = DateTime.now();
    final daily = dailyDuas(catalog);
    final dua = daily.isEmpty
        ? null
        : daily[DateTime.utc(
                now.year,
                now.month,
                now.day,
              ).difference(DateTime.utc(2020)).inDays %
              daily.length];

    return [
      Row(
        children: [
          const Icon(
            Icons.wb_sunny_outlined,
            color: AppColors.secondaryDark,
            size: 22,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Assalamu alaikum',
              style: AppTextStyles.titleMedium(
                context,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${now.day}/${now.month}',
            style: AppTextStyles.labelLarge(context),
          ),
        ],
      ),
      const SizedBox(height: 18),
      ExploreHero(
        title: 'Al Quran',
        subtitle: 'A verse. A moment. A closer connection.',
        asset: 'assets/explore/explore-quran.png',
        icon: Icons.menu_book_rounded,
        child: FilledButton.icon(
          key: const ValueKey('explore-quran'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.secondaryLight,
            foregroundColor: AppColors.primaryDark,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: () => openExplore(context, QuranScreen(catalog: catalog)),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: const Text('Browse Quran'),
        ),
      ),
      const SizedBox(height: 14),

      ListenableBuilder(
        listenable: store,
        builder: (context, _) => _continueReading(context, store, catalog),
      ),
      AppButtonGroup(
        axis: AppButtonGroup.forTextScale(context),
        children: [
          ExploreOutlinedAction(
            label: 'Saved',
            icon: Icons.bookmarks_outlined,
            onPressed: () =>
                openExplore(context, ExploreSavedScreen(catalog: catalog)),
          ),
          ExploreOutlinedAction(
            label: 'Downloads',
            icon: Icons.download_for_offline_outlined,
            onPressed: () =>
                openExplore(context, const ExploreDownloadsScreen()),
          ),
        ],
      ),
      ExploreSyncStatus(store: store),
      const SizedBox(height: 26),
      const ExploreSectionTitle(title: 'For your everyday'),
      const SizedBox(height: 14),

      LayoutBuilder(
        builder: (context, bounds) =>
            _features(context, catalog, bounds.maxWidth),
      ),
      _salah(context, catalog),
      const SizedBox(height: 26),
      const ExploreSectionTitle(title: 'Play & discover'),
      const SizedBox(height: 12),
      ExploreFeatureTile(
        key: const ValueKey('explore-games'),
        compact: true,
        title: 'Games',
        subtitle: 'A masjid adventure and sliding picture puzzles',
        icon: Icons.sports_esports_outlined,
        asset: 'assets/explore/games/runner-preview.webp',
        tint: const Color(0xFFE3F1EA),
        onTap: () => openExplore(context, const GamesScreen()),
      ),
      if (dua != null) ...[
        const SizedBox(height: 26),
        const ExploreSectionTitle(title: 'A dua for today'),
        const SizedBox(height: 12),

        ExploreSurface(
          onTap: () =>
              openExplore(context, DuaScreen(catalog: catalog, item: dua)),
          child: Row(
            children: [
              const Icon(
                Icons.favorite_border_rounded,
                color: AppColors.primary,
                size: 30,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  dua['title'] as String,
                  style: AppTextStyles.titleMedium(context),
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: AppColors.primary),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _continueReading(
    BuildContext context,
    ExploreStore store,
    ExploreCatalog catalog,
  ) {
    final reading = store.value('reading', 'quran');
    final id = (reading['surah'] as num?)?.toInt();
    if (id == null || id < 1 || id > catalog.surahs.length) {
      return const SizedBox.shrink();
    }
    final surah = catalog.surahs[id - 1];
    final ayah = ((reading['ayah'] as num?)?.toInt() ?? 1).clamp(
      1,
      (surah['ayahs'] as List).length,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ExploreSurface(
        radius: 18,
        padding: 16,
        onTap: () => openExplore(
          context,
          QuranReader(catalog: catalog, surahId: id, initialAyah: ayah),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.bookmark_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    'Continue reading',
                    style: AppTextStyles.labelLarge(
                      context,
                    ).copyWith(color: AppColors.primary),
                  ),
                  Text(
                    '${surah['name']} · Ayah $ayah',
                    style: AppTextStyles.titleMedium(context),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  Widget _features(BuildContext context, ExploreCatalog catalog, double width) {
    final columns =
        width < 340 || MediaQuery.textScalerOf(context).scale(1) > 1.3
        ? 1
        : width >= 780
        ? 4
        : 2;
    final items = [
      ExploreFeatureTile(
        key: const ValueKey('explore-duas'),
        title: 'Daily Duas',
        subtitle: 'For the moments that matter',
        icon: Icons.volunteer_activism_outlined,
        asset: 'assets/explore/explore-dua.png',
        tint: const Color(0xFFE3F1EA),
        onTap: () => openExplore(context, DevotionsScreen(catalog: catalog)),
      ),
      ExploreFeatureTile(
        key: const ValueKey('explore-adhkar'),
        title: 'Adhkar & Tasbih',
        subtitle: 'Find your rhythm of remembrance',
        icon: Icons.grain_rounded,
        asset: 'assets/explore/explore-beads.png',
        tint: const Color(0xFFFFEBC5),
        onTap: () => openExplore(
          context,
          DevotionsScreen(catalog: catalog, adhkar: true),
        ),
      ),
      ExploreFeatureTile(
        key: const ValueKey('explore-prayerTimes'),
        title: 'Prayer Times',
        subtitle: 'A little space for every prayer',
        icon: Icons.schedule_rounded,
        asset: 'assets/explore/explore-mosque.png',
        tint: Colors.white,
        onTap: () => openExplore(context, const PrayerScreen()),
      ),
      ExploreFeatureTile(
        key: const ValueKey('explore-qibla'),
        title: 'Qibla',
        subtitle: 'Turn towards the Kaaba',
        icon: Icons.explore_rounded,
        asset: 'assets/explore/explore-qibla.png',
        tint: const Color(0xFFE4EDF7),
        onTap: () => openExplore(context, const QiblaScreen()),
      ),
    ];

    return Column(
      children: [
        for (var i = 0; i < items.length; i += columns)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  for (final item in items.skip(i).take(columns))
                    Expanded(child: item),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _salah(BuildContext context, ExploreCatalog catalog) => ExploreSurface(
    color: const Color(0xFFE3F1EA),
    inkKey: const ValueKey('explore-salah'),
    onTap: () => openExplore(context, SalahScreen(catalog: catalog)),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Salah, step by step',
                style: AppTextStyles.titleLarge(context).copyWith(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Wudu, prayer and the words you recite.',
                style: AppTextStyles.bodyMedium(
                  context,
                ).copyWith(color: AppColors.textBody),
              ),
              const SizedBox(height: 12),
              const Icon(Icons.arrow_forward_rounded, color: AppColors.primary),
            ],
          ),
        ),
        if (MediaQuery.textScalerOf(context).scale(1) < 1.4)
          ExcludeSemantics(
            child: Image.asset(
              'assets/explore/explore-salah.png',
              width: 96,
              height: 108,
              fit: BoxFit.contain,
              cacheWidth: 384,
            ),
          ),
      ],
    ),
  );
}

class ExploreSourcesScreen extends StatelessWidget {
  const ExploreSourcesScreen({required this.catalog, super.key});
  final ExploreCatalog catalog;
  @override
  Widget build(BuildContext context) => ExplorePage(
    title: 'Sources and credits',
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectableText(
            'Quran Arabic: Tanzil Uthmani text, version 1.1. Copyright © 2007–2021 Tanzil Project. Verbatim source text; CC BY 3.0 and Tanzil no-change terms. The opening Bismillah is displayed separately from numbered ayahs.\nhttps://tanzil.net/docs/text_license\n\n'
            'Translations and footnotes: QuranEnc — Muhammad Junagarhi (Urdu), Noor International Center / english_saheeh (English).\nhttps://quranenc.com/en/home/api\n\n'
            'English edition: ${catalog.editions['english_saheeh']['version']} · Urdu edition: ${catalog.editions['urdu_junagarhi']['version']}\n\n'
            'Quran recitation: Mishary Rashid Alafasy, Hafs an Asim, MP3Quran catalog 123. Individual ayah recitations and the Quran 17:24 dua recording use EveryAyah’s Alafasy 128kbps collection.\nhttps://mp3quran.net\nhttps://everyayah.com\n\n'
            'Duas and adhkar: Hisn al-Muslim by Saeed ibn Ali ibn Wahf al-Qahtani. Arabic, English and audio from hisnmuslim.com. Urdu meanings prepared for AI.QARI; Quran excerpts use the published Urdu translation.\nhttps://www.hisnmuslim.com\n\n'
            'Prayer calculations: Adhan Dart, configurable calculation methods. Qibla uses true-north correction on Android. Location stays on this device and is not added to cloud Explore records.',
          ),
          const SizedBox(height: 16),
          for (final entry in const {
            'Tanzil source and license': 'https://tanzil.net/docs/text_license',
            'QuranEnc translations': 'https://quranenc.com/en/home/api',
            'MP3Quran recordings': 'https://mp3quran.net',
            'Ayah recitations': 'https://everyayah.com/recitations_ayat.html',
            'Hisn al-Muslim': 'https://www.hisnmuslim.com',
          }.entries)
            TextButton.icon(
              onPressed: () => exploreAction(context, () async {
                if (!await launchUrl(
                  Uri.parse(entry.value),
                  mode: LaunchMode.externalApplication,
                )) {
                  throw StateError('Could not open this source.');
                }
              }),
              icon: const Icon(Icons.open_in_new),
              label: Text(entry.key),
            ),
        ],
      ),
    ),
  );
}
