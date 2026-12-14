import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/index.dart';
import '../services/explore_catalog.dart';
import '../services/explore_store.dart';
import '../services/explore_audio.dart';
import 'explore_widgets.dart';
import 'explore_visuals.dart';
import 'quran_screen.dart';
import 'devotions_screen.dart';

Widget _savedItemIcon(String kind) => CircleAvatar(
  backgroundColor: AppColors.primaryContainer,
  child: Icon(
    kind == 'quran' ? Icons.menu_book_outlined : Icons.bookmark_outline,
    color: AppColors.primary,
  ),
);

class ExploreSavedScreen extends ConsumerWidget {
  const ExploreSavedScreen({required this.catalog, super.key});
  final ExploreCatalog catalog;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(exploreStoreProvider);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final rows =
            store.records.values
                .where(
                  (r) =>
                      r['kind'] == 'saved' &&
                      (r['value'] as Map)['saved'] == true,
                )
                .toList()
              ..sort(
                (a, b) => '${b['updated_at']}'.compareTo('${a['updated_at']}'),
              );
        return ExplorePage(
          title: 'Saved',
          child: Column(
            children: [
              ExploreSyncStatus(store: store),
              Expanded(
                child: rows.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          const ExploreHero(
                            title: 'Keep what speaks to you',
                            subtitle:
                                'Your personal collection of ayahs and duas.',
                            icon: Icons.bookmark_outline,
                            asset: 'assets/explore/explore-quran.png',
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Bookmark an ayah or save a dua. Your collection will be waiting here.',
                          ),
                          const SizedBox(height: 16),
                          const _BrowseLibraryActions(),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        itemCount: rows.length + 1,
                        itemBuilder: (context, i) {
                          if (i == 0) {
                            return const Padding(
                              padding: EdgeInsets.only(bottom: 22),
                              child: ExploreHero(
                                title: 'Your saved collection',
                                subtitle:
                                    'Return to the words you want to keep close.',
                                icon: Icons.bookmark_outline,
                                asset: 'assets/explore/explore-quran.png',
                              ),
                            );
                          }

                          return _savedTile(context, store, rows[i - 1]);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _savedTile(
    BuildContext context,
    ExploreStore store,
    Map<String, dynamic> row,
  ) {
    final id = row['entry_key'] as String;
    final parts = id.split(':');
    final title = (row['value'] as Map)['title'] as String? ?? 'Saved item';
    final image = parts.first == 'dua' && parts.length == 2
        ? duaIllustrationAssetFor(parts.last)
        : null;
    return _libraryTile(
      title: title,
      subtitle: parts.first == 'quran'
          ? 'Quran · Continue reading'
          : 'Dua · Read and listen',
      leading: image == null
          ? _savedItemIcon(parts.first)
          : ExcludeSemantics(
              child: Image.asset(
                image,
                width: 56,
                height: 56,
                fit: BoxFit.contain,
                cacheWidth: 224,
              ),
            ),
      trailing: IconButton(
        tooltip: 'Remove saved item',
        icon: const Icon(Icons.bookmark_remove_outlined),
        onPressed: () =>
            exploreAction(context, () => store.toggleSaved(id, title)),
      ),
      onTap: () => exploreAction(context, () async {
        openExplore(context, _destination(parts, title));
      }),
    );
  }

  Widget _destination(List<String> parts, String title) {
    if (parts.first == 'quran') {
      final surah = parts.length == 3 ? int.tryParse(parts[1]) : null;
      final ayah = parts.length == 3 ? int.tryParse(parts[2]) : null;
      if (surah == null ||
          ayah == null ||
          surah < 1 ||
          surah > catalog.surahs.length ||
          ayah < 1 ||
          ayah > (catalog.surahs[surah - 1]['ayahs'] as List).length) {
        throw StateError(
          'This saved ayah is unavailable. Remove it and bookmark the ayah again.',
        );
      }
      return QuranReader(catalog: catalog, surahId: surah, initialAyah: ayah);
    }
    if (parts.first == 'dua' && parts.length == 2) {
      // Daily entries include custom IDs and take precedence over chapter items.
      final item = dailyDuas(catalog)
          .followedBy(
            catalog.chapters.expand(
              (c) => (c['items'] as List).cast<Map<String, dynamic>>(),
            ),
          )
          .where((d) => '${d['id']}' == parts.last)
          .firstOrNull;
      if (item == null) {
        throw StateError(
          'This saved dua is unavailable. Remove it and save the dua again.',
        );
      }
      return DuaScreen(catalog: catalog, item: {...item, 'title': title});
    }
    throw StateError(
      'This saved item is unavailable. Remove it and save the item again.',
    );
  }
}

Widget _libraryTile({
  required Widget leading,
  required String title,
  required String subtitle,
  required Widget trailing,
  required VoidCallback onTap,
}) => Card(
  color: Colors.white,
  margin: const EdgeInsets.only(bottom: 12),
  child: ListTile(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    contentPadding: const EdgeInsets.all(16),
    leading: leading,
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: trailing,
    onTap: onTap,
  ),
);

class ExploreDownloadsScreen extends StatefulWidget {
  const ExploreDownloadsScreen({super.key});
  @override
  State<ExploreDownloadsScreen> createState() => _DownloadsState();
}

class _DownloadsState extends State<ExploreDownloadsScreen> {
  late Future<void> _load = ExploreDownloads.shared.load();
  @override
  Widget build(BuildContext context) => ExplorePage(
    title: 'Downloads',
    child: FutureBuilder<void>(
      future: _load,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Downloads unavailable',
                style: AppTextStyles.titleLarge(context),
              ),
              const SizedBox(height: 12),
              const Text(
                'Check the device storage, then try loading your recordings again.',
              ),
              TextButton(
                onPressed: () =>
                    setState(() => _load = ExploreDownloads.shared.load()),
                child: const Text('Try again'),
              ),
            ],
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final downloads = ExploreDownloads.shared;
        return ListenableBuilder(
          listenable: downloads,
          builder: (context, _) {
            final files = downloads.files.values.toList();
            if (files.isEmpty && downloads.progress.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const ExploreHero(
                    title: 'Listen wherever you are',
                    subtitle: 'Keep your recordings close, even offline.',
                    icon: Icons.offline_pin_outlined,
                    asset: 'assets/explore/explore-quran.png',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Use the download button beside a Quran or dua recording to keep it here for offline listening.',
                  ),
                  const SizedBox(height: 16),
                  const _BrowseLibraryActions(),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const ExploreHero(
                  title: 'Ready for offline listening',
                  subtitle: 'Your downloaded Quran and dua recordings.',
                  icon: Icons.offline_pin_outlined,
                  asset: 'assets/explore/explore-quran.png',
                ),
                const SizedBox(height: 24),
                if (downloads.progress.isNotEmpty)
                  Text('Downloading', style: AppTextStyles.titleLarge(context)),
                for (final id in downloads.progress.keys)
                  ListTile(
                    title: Text(id),
                    subtitle: LinearProgressIndicator(
                      value: downloads.progress[id],
                      semanticsLabel: 'Downloading $id',
                    ),
                    trailing: IconButton(
                      tooltip: 'Cancel download',
                      onPressed: () => downloads.cancel(id),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                if (files.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 8),
                    child: Text(
                      'Ready to listen',
                      style: AppTextStyles.titleLarge(context),
                    ),
                  ),
                for (final file in files)
                  _downloadTile(context, downloads, file),
              ],
            );
          },
        );
      },
    ),
  );
  Widget _downloadTile(
    BuildContext context,
    ExploreDownloads downloads,
    Map<String, dynamic> file,
  ) => _libraryTile(
    leading: const Icon(Icons.play_circle_outline, color: AppColors.primary),
    title: file['title'] as String,
    subtitle:
        '${((file['bytes'] as num) / 1048576).toStringAsFixed(1)} MB · Available offline',
    onTap: () => exploreAction(context, () async {
      final audio = await ExploreAudio.instance();
      await audio.open([
        ExploreTrack(
          file['id'] as String,
          file['title'] as String,
          file['url'] as String,
          author: file['author'] as String,
        ),
      ], 0);
    }),
    trailing: IconButton(
      tooltip: 'Remove download',
      icon: const Icon(Icons.delete_outline),
      onPressed: () async {
        final remove = await confirmAction(
          context,
          title: 'Remove downloaded audio?',
          message: file['title'] as String,
          confirm: 'Remove',
          filled: false,
        );
        if (remove == true && context.mounted) {
          await exploreAction(context, () async {
            await ExploreAudio.stopActive();
            await downloads.remove(file['id'] as String);
          });
        }
      },
    ),
  );
}

class _BrowseLibraryActions extends StatelessWidget {
  const _BrowseLibraryActions();
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 8,
    children: [
      for (final quran in [true, false])
        OutlinedButton.icon(
          icon: Icon(quran ? Icons.menu_book_outlined : Icons.bookmark_outline),
          label: Text(quran ? 'Browse Quran' : 'Browse duas'),
          onPressed: () => exploreAction(context, () async {
            final catalog = await ExploreCatalog.load();
            if (!context.mounted) return;
            openExplore(
              context,
              quran
                  ? QuranScreen(catalog: catalog)
                  : DevotionsScreen(catalog: catalog),
            );
          }),
        ),
    ],
  );
}
