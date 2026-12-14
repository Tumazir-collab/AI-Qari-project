import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../shared/index.dart';
import '../services/explore_catalog.dart';
import '../services/explore_store.dart';
import '../services/explore_audio.dart';
import '../services/explore_haptics.dart';
import 'tasbih_tree.dart';
import 'explore_widgets.dart';
import 'explore_visuals.dart';

const duaIllustrationSlugs = <int, String>{
  1: 'waking-up',
  105: 'bedtime',
  178: 'before-eating',
  180: 'after-eating',
  10: 'entering-toilet',
  11: 'leaving-toilet',
  12: 'before-wudu',
  13: 'after-wudu',
  5: 'getting-dressed',
  6: 'new-clothes',
  16: 'leaving-home',
  18: 'entering-home',
  20: 'entering-mosque',
  21: 'leaving-mosque',
  25: 'after-adhan',
  206: 'boarding-transport',
  207: 'travelling',
  217: 'returning-travel',
  208: 'entering-town',
  209: 'market',
  172: 'rain',
  173: 'after-rain',
  166: 'wind',
  188: 'sneezing',
  -188: 'reply-sneeze',
  147: 'visiting-sick',
  243: 'bodily-pain',
  121: 'worry-sadness',
  250: 'forgiveness',
  -1724: 'parents',
};

String? duaIllustrationAssetFor(Object? id) {
  final slug = duaIllustrationSlugs[int.tryParse('$id')];
  return slug == null ? null : 'assets/explore/duas/$slug.webp';
}

Map<String, dynamic> _dailyDua(ExploreCatalog catalog, int id) {
  final chapter = id == 78 ? 77 : id;
  final items = catalog.items(chapter);
  final selected = const {28: 105, 15: 25, 34: 121, 129: 250}[id];
  final item = selected == null
      ? items.first
      : items.firstWhere((entry) => entry['id'] == selected);
  return {
    ...item,
    'title': const {
      1: 'Waking up',
      28: 'Before sleeping',
      69: 'Before eating',
      70: 'After eating',
      6: 'Entering the toilet',
      7: 'Leaving the toilet',
      8: 'Before wudu',
      9: 'After wudu',
      2: 'Getting dressed',
      3: 'New clothes',
      10: 'Leaving home',
      11: 'Entering home',
      13: 'Entering the mosque',
      14: 'Leaving the mosque',
      15: 'After adhan',
      95: 'Boarding transport',
      96: 'Travelling',
      105: 'Returning from travel',
      97: 'Entering a town',
      98: 'Entering the market',
      64: 'When rain falls',
      65: 'After rain',
      61: 'When the wind blows',
      77: 'Sneezing',
      78: 'Replying to a sneeze',
      49: 'Visiting the sick',
      124: 'Bodily pain',
      34: 'Worry and sadness',
      129: 'Seeking forgiveness',
    }[id]!,
    'chapter': chapter,
    if (id == 78) 'id': -188,
  };
}

List<Map<String, dynamic>> dailyDuas(ExploreCatalog catalog) => [
  for (final id in catalog.daily) _dailyDua(catalog, id),
  {
    ...(catalog.surahs[16]['ayahs'] as List)[23] as Map<String, dynamic>,
    'id': -1724,
    'title': 'For parents',
    'chapter': 0,
    'reference': 'Quran 17:24',
    'audio': 'https://everyayah.com/data/Alafasy_128kbps/017024.mp3',
    'audio_author': 'Mishary Rashid Alafasy · EveryAyah',
    'repeat': 1,
  },
];

class DevotionsScreen extends StatefulWidget {
  const DevotionsScreen({
    required this.catalog,
    this.adhkar = false,
    super.key,
  });
  final ExploreCatalog catalog;
  final bool adhkar;
  @override
  State<DevotionsScreen> createState() => _DevotionsScreenState();
}

class _DevotionsScreenState extends State<DevotionsScreen> {
  String _query = '', _topic = 'All';
  final _libraryScroll = ScrollController();
  final _searchFocus = FocusNode();
  final _search = TextEditingController();
  @override
  void dispose() {
    _libraryScroll.dispose();
    _searchFocus.dispose();
    _search.dispose();
    super.dispose();
  }

  static String topicFor(String title) {
    title = title.toLowerCase();
    if (RegExp('wudu|mosque|adhan').hasMatch(title.toLowerCase())) {
      return 'Prayer';
    }
    if (RegExp(
      'sick|pain|sadness|forgiveness|parents|Sneez|sneez',
    ).hasMatch(title)) {
      return 'Wellbeing';
    }
    if (RegExp('home|toilet|clothes|dressed').hasMatch(title)) return 'Home';
    return 'Daily life';
  }

  static IconData iconFor(String topic) => switch (topic) {
    'Prayer' => Icons.mosque_outlined,
    'Home' => Icons.home_outlined,
    'Wellbeing' => Icons.bookmark_outline,
    _ => Icons.wb_sunny_outlined,
  };

  @override
  Widget build(BuildContext context) {
    if (widget.adhkar) {
      return ExplorePage(
        title: 'Adhkar & Tasbih',
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const ExploreHero(
              title: 'A moment of remembrance',
              subtitle: 'Begin and end your day with dhikr.',
              icon: Icons.wb_twilight,
              asset: 'assets/explore/explore-beads.png',
            ),
            const SizedBox(height: 26),
            Text('Daily collections', style: AppTextStyles.titleLarge(context)),
            const SizedBox(height: 12),
            for (final entry in [
              (
                'Morning adhkar',
                27,
                'morning',
                Icons.wb_sunny_outlined,
                'Welcome a new day',
                AppColors.secondaryContainer,
              ),
              (
                'Evening adhkar',
                27,
                'evening',
                Icons.nights_stay_outlined,
                'A peaceful close to your day',
                AppColors.lavender,
              ),
              (
                'After salah',
                25,
                'after-salah',
                Icons.mosque_outlined,
                'Stay a little longer in remembrance',
                AppColors.successContainer,
              ),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ExploreFeatureTile(
                  compact: true,
                  title: entry.$1,
                  subtitle: entry.$5,
                  icon: entry.$4,
                  tint: entry.$6,
                  onTap: () => openExplore(
                    context,
                    AdhkarSession(
                      catalog: widget.catalog,
                      chapter: entry.$2,
                      title: entry.$1,
                      session: entry.$3,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Material(
              color: AppColors.primaryDark,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => openExplore(context, const TasbihScreen()),
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.grain,
                        color: AppColors.secondaryLight,
                        size: 40,
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your own rhythm',
                              style: AppTextStyles.titleLarge(
                                context,
                              ).copyWith(color: Colors.white),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Open tasbih counter',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward,
                        color: AppColors.secondaryLight,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final query = ExploreCatalog.searchable(_query.trim());
    final items = dailyDuas(widget.catalog)
        .where(
          (d) =>
              (_topic == 'All' || topicFor(d['title'] as String) == _topic) &&
              ExploreCatalog.searchable(
                '${d['title']} ${d['ar']} ${d['en']} ${widget.catalog.urdu['${d['id']}'] ?? d['ur'] ?? ''}',
              ).contains(query),
        )
        .toList();
    return ExplorePage(
      title: 'Daily Duas',
      actions: [
        IconButton(
          tooltip: 'Search and filter duas',
          icon: const Icon(Icons.search),
          onPressed: () {
            _libraryScroll.jumpTo(0);
            _searchFocus.requestFocus();
          },
        ),
      ],
      child: ListView(
        controller: _libraryScroll,
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _search,
            focusNode: _searchFocus,
            decoration: InputDecoration(
              labelText: 'Search daily duas',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final topic in [
                  'All',
                  'Daily life',
                  'Home',
                  'Prayer',
                  'Wellbeing',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(topic),
                      selected: _topic == topic,
                      onSelected: (_) => setState(() => _topic = topic),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text(
            _topic == 'All' ? 'Everyday moments' : _topic,
            style: AppTextStyles.titleLarge(context),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty) ...[
            Text('No duas found', style: AppTextStyles.titleLarge(context)),
            const SizedBox(height: 8),
            const Text(
              'Try another topic or search in Arabic, Urdu or English.',
            ),
          ],
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ExploreFeatureTile(
                compact: true,
                title: item['title'] as String,
                subtitle: topicFor(item['title'] as String),
                icon: iconFor(topicFor(item['title'] as String)),
                tint: Colors.white,
                asset: duaIllustrationAssetFor(item['id']),
                onTap: () => openExplore(
                  context,
                  DuaScreen(catalog: widget.catalog, item: item),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class DuaScreen extends ConsumerStatefulWidget {
  const DuaScreen({required this.catalog, required this.item, super.key});
  final ExploreCatalog catalog;
  final Map<String, dynamic> item;
  @override
  ConsumerState<DuaScreen> createState() => _DuaScreenState();
}

class _DuaScreenState extends ConsumerState<DuaScreen> {
  String _language = 'ur';
  @override
  Widget build(BuildContext context) {
    final store = ref.watch(exploreStoreProvider);
    final item = widget.item;
    final illustration = duaIllustrationAssetFor(item['id']);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => ExplorePage(
        title: item['title'] as String? ?? 'Dua',
        actions: [
          IconButton(
            tooltip: store.saved('dua:${item['id']}')
                ? 'Remove saved dua'
                : 'Save dua',
            onPressed: () => exploreAction(
              context,
              () => store.toggleSaved(
                'dua:${item['id']}',
                item['title'] as String? ?? 'Dua',
              ),
            ),
            icon: Icon(
              store.saved('dua:${item['id']}')
                  ? Icons.bookmark
                  : Icons.bookmark_outline,
            ),
          ),
        ],
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ExploreSyncStatus(store: store),
            if (illustration != null) ...[
              Center(
                child: ExcludeSemantics(
                  child: Image.asset(
                    illustration,
                    width: 128,
                    height: 128,
                    fit: BoxFit.contain,
                    cacheWidth: 512,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.secondary.withValues(alpha: .55),
                ),
              ),
              child: SelectableText(
                item['ar'] as String,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontFamily: 'NotoNaskhArabic',
                  fontSize: 30,
                  color: AppColors.primaryDark,
                  height: 1.8,
                ),
              ),
            ),
            const SizedBox(height: 20),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ur', label: Text('Urdu')),
                ButtonSegment(value: 'en', label: Text('English')),
              ],
              selected: {_language},
              onSelectionChanged: (v) => setState(() => _language = v.first),
            ),
            const SizedBox(height: 18),
            Text('Meaning', style: AppTextStyles.titleMedium(context)),
            const SizedBox(height: 12),
            SelectableText(
              _language == 'ur' && (item['ur'] is String)
                  ? item['ur'] as String
                  : widget.catalog.meaning(item, _language),
              textDirection: _language == 'ur'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              style: _language == 'ur'
                  ? const TextStyle(
                      fontFamily: 'NotoNaskhArabic',
                      fontSize: 22,
                      height: 1.7,
                    )
                  : AppTextStyles.bodyLarge(context),
            ),
            const SizedBox(height: 20),
            SelectableText(
              item['reference'] as String,
              style: AppTextStyles.bodySmall(context),
            ),
            const SizedBox(height: 12),
            ExploreOutlinedAction(
              label: store.saved('dua:${item['id']}')
                  ? 'Saved to your collection'
                  : 'Save dua',
              icon: store.saved('dua:${item['id']}')
                  ? Icons.bookmark
                  : Icons.bookmark_outline,
              onPressed: () => exploreAction(
                context,
                () => store.toggleSaved(
                  'dua:${item['id']}',
                  item['title'] as String? ?? 'Dua',
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (item['audio'] is String)
              ExploreAudioActions(
                track: ExploreTrack(
                  'dua-${item['id']}',
                  item['title'] as String? ?? 'Dua',
                  item['audio'] as String,
                  author:
                      item['audio_author'] as String? ??
                      'Hisn al-Muslim source recording',
                ),
                store: store,
              ),
          ],
        ),
      ),
    );
  }
}

class AdhkarSession extends ConsumerStatefulWidget {
  const AdhkarSession({
    required this.catalog,
    required this.chapter,
    required this.title,
    required this.session,
    super.key,
  });
  final ExploreCatalog catalog;
  final int chapter;
  final String title, session;
  @override
  ConsumerState<AdhkarSession> createState() => _AdhkarSessionState();
}

class _AdhkarSessionState extends ConsumerState<AdhkarSession> {
  int _index = 0;
  bool _busy = false;
  String _prayer = 'Dhuhr', _language = 'ur';

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(exploreStoreProvider);
    final items = widget.catalog.items(widget.chapter).where((item) {
      if (widget.chapter == 25) {
        if (item['id'] == 72) return _prayer == 'Fajr' || _prayer == 'Maghrib';
        if (item['id'] == 73) return _prayer == 'Fajr';
      }
      if (widget.session == 'morning' && item['id'] == 97) return false;
      if (widget.session == 'evening' && item['id'] == 95) return false;
      return true;
    }).toList();
    if (items.isEmpty) {
      return const ExplorePage(
        title: 'Adhkar',
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'This collection is unavailable. Choose another collection.',
            ),
          ),
        ),
      );
    }
    final item = items[_index];
    int repetitions(Map<String, dynamic> row) => row['id'] == 83
        ? 7
        : row['id'] == 70 && (_prayer == 'Fajr' || _prayer == 'Maghrib')
        ? 3
        : row['repeat'] as int;
    final target = repetitions(item);
    final date = DateTime.now().toIso8601String().substring(0, 10);
    String itemKey(Map<String, dynamic> row) =>
        '${widget.session}/${widget.chapter == 25 ? _prayer : ""}/$date/${row['id']}';
    final key = itemKey(item);
    final icon = switch (widget.session) {
      'evening' => Icons.nights_stay_outlined,
      'after-salah' => Icons.mosque_outlined,
      _ => Icons.wb_sunny_outlined,
    };
    final introduction = switch (widget.session) {
      'evening' => 'A peaceful close to your day',
      'after-salah' => 'Stay a little longer in remembrance',
      _ => 'Welcome a new day with remembrance',
    };
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final count = (store.value('adhkar', key)['count'] as num? ?? 0)
            .toInt()
            .clamp(0, target);
        var sessionCount = 0, sessionTarget = 0;
        for (final row in items) {
          final goal = repetitions(row);
          sessionTarget += goal;
          sessionCount +=
              (store.value('adhkar', itemKey(row))['count'] as num? ?? 0)
                  .toInt()
                  .clamp(0, goal);
        }
        Future<void> changeCount(int delta) async {
          if (_busy) return;
          setState(() => _busy = true);
          await exploreAction(
            context,
            () => store.change('adhkar', key, {
              'count': (count + delta).clamp(0, target),
            }),
          );
          if (mounted) setState(() => _busy = false);
        }

        return ExplorePage(
          title: widget.title,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              ExploreSyncStatus(store: store),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, color: AppColors.secondaryLight, size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            introduction,
                            style: AppTextStyles.titleMedium(context).copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        Text(
                          'Step ${_index + 1} of ${items.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '$sessionCount / $sessionTarget repetitions',
                          style: const TextStyle(color: Color(0xFFD8EFE8)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      key: const ValueKey('adhkar-session-progress'),
                      value: sessionTarget == 0
                          ? 0
                          : sessionCount / sessionTarget,
                      semanticsLabel:
                          'Collection repetitions: $sessionCount of $sessionTarget',
                      color: AppColors.secondaryLight,
                      backgroundColor: AppColors.primary,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ),
              ),
              if (widget.chapter == 25) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                    labelText: 'Prayer',
                    prefixIcon: Icon(Icons.mosque_outlined),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  isExpanded: true,
                  initialValue: _prayer,
                  items: [
                    for (final name in [
                      'Fajr',
                      'Dhuhr',
                      'Asr',
                      'Maghrib',
                      'Isha',
                    ])
                      DropdownMenuItem(value: name, child: Text('After $name')),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() {
                              _prayer = value;
                              _index = 0;
                            });
                          }
                        },
                ),
              ],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryLight.withValues(
                            alpha: .28,
                          ),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Text(
                          'Repeat $target ${target == 1 ? 'time' : 'times'}',
                          style: AppTextStyles.bodySmall(context).copyWith(
                            color: AppColors.secondaryDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SelectableText(
                      item['ar'] as String,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontFamily: 'NotoNaskhArabic',
                        fontSize: 28,
                        height: 1.9,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Divider(height: 1),
                    ),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        Text(
                          'Meaning',
                          style: AppTextStyles.titleMedium(context),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final language in const [
                              ('ur', 'Urdu'),
                              ('en', 'English'),
                            ])
                              ChoiceChip(
                                label: Text(language.$2),
                                selected: _language == language.$1,
                                onSelected: (_) =>
                                    setState(() => _language = language.$1),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      widget.catalog.meaning(item, _language),
                      textDirection: _language == 'ur'
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: _language == 'ur'
                          ? const TextStyle(
                              fontFamily: 'NotoNaskhArabic',
                              fontSize: 21,
                              height: 1.7,
                            )
                          : AppTextStyles.bodyLarge(
                              context,
                            ).copyWith(height: 1.6),
                    ),
                    const SizedBox(height: 12),
                    ExploreAudioActions(
                      track: ExploreTrack(
                        'dua-${item['id']}',
                        widget.title,
                        item['audio'] as String,
                        author: 'Hisn al-Muslim',
                      ),
                      store: store,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.successContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      liveRegion: true,
                      label: 'Repetitions completed',
                      child: Text(
                        '$count / $target',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.headlineMedium(context).copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppButton(
                      label: count >= target ? 'Completed' : 'Count repetition',
                      fullWidth: true,
                      onPressed: count >= target || _busy
                          ? null
                          : () => changeCount(1),
                    ),
                    const SizedBox(height: 10),
                    AppButtonGroup(
                      axis: AppButtonGroup.forTextScale(context),
                      children: [
                        OutlinedButton.icon(
                          onPressed: count == 0 || _busy
                              ? null
                              : () => changeCount(-1),
                          icon: const Icon(Icons.undo_rounded, size: 20),
                          label: const Text('Undo'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _index == items.length - 1 || _busy
                              ? null
                              : () => setState(() => _index++),
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 20,
                          ),
                          label: const Text('Next'),
                        ),
                      ],
                    ),
                    if (sessionCount == sessionTarget) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Collection completed for today',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _index == 0 || _busy
                      ? null
                      : () => setState(() => _index--),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Previous'),
                ),
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 12),
                title: const Text('About this dhikr'),
                children: [
                  const Text(
                    'Count each repetition as you recite. Your progress is saved for today; Next moves between adhkar without marking them complete.',
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    item['reference'] as String,
                    style: AppTextStyles.bodySmall(context),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class TasbihScreen extends ConsumerStatefulWidget {
  const TasbihScreen({super.key});
  @override
  ConsumerState<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends ConsumerState<TasbihScreen> {
  bool _busy = false, _labelEdited = false, _warnedHaptics = false;
  final _label = TextEditingController(text: 'SubhanAllah');
  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<int?> _pickTarget(int target) async {
    var text = '$target';
    final form = GlobalKey<FormState>();
    return showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Personal target'),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: text,
            onChanged: (v) => text = v,
            keyboardType: TextInputType.number,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            decoration: const InputDecoration(labelText: '1–10,000'),
            validator: (v) {
              final n = int.tryParse(v?.trim() ?? '');
              return n != null && n >= 1 && n <= 10000
                  ? null
                  : 'Enter a whole number from 1 to 10,000.';
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, int.parse(text.trim()));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(exploreStoreProvider);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final settings = store.value('preferences', 'tasbih');
        final savedLabel = settings['label'] as String? ?? 'SubhanAllah';
        if (!_labelEdited && _label.text != savedLabel) {
          _label.text = savedLabel;
        }
        final session = settings['session'] as String?;
        final record = session == null
            ? <String, dynamic>{}
            : store.value('counter', session);
        final count = (record['count'] as num? ?? 0).toInt();
        final target = ((settings['target'] as num? ?? 33).toInt()).clamp(
          1,
          10000,
        );
        final history =
            store.records.values.where((r) => r['kind'] == 'counter').toList()
              ..sort(
                (a, b) => '${b['updated_at']}'.compareTo('${a['updated_at']}'),
              );
        Future<void> updateSettings(Map<String, dynamic> changes) async {
          if (_busy) return;
          setState(() => _busy = true);
          await exploreAction(
            context,
            () => store.change('preferences', 'tasbih', {
              ...store.value('preferences', 'tasbih'),
              ...changes,
            }),
          );
          if (mounted) setState(() => _busy = false);
        }

        Future<void> changeCount(int delta) async {
          if (_busy) return;
          setState(() => _busy = true);
          await exploreAction(context, () async {
            final label = _label.text.trim();
            if (label.isEmpty) {
              throw StateError('Enter a dhikr or personal label first.');
            }
            final id = session ?? const Uuid().v4();
            if (session == null || settings['label'] != label) {
              await store.change('preferences', 'tasbih', {
                ...settings,
                'session': id,
                'target': target,
                'label': label,
              });
            }
            await store.change('counter', id, {
              'target': target,
              'label': label,
            }, delta: delta);
            if (_label.text.trim() == label) _labelEdited = false;
            if (settings['haptic'] != false) {
              final pulsed = await ExploreHaptics.pulse(
                complete: delta > 0 && count < target && count + 1 >= target,
              );
              if (!pulsed && !_warnedHaptics && context.mounted) {
                _warnedHaptics = true;
                showAppMessage(
                  context,
                  'Vibration may be disabled in your phone’s touch-vibration settings, or unavailable on this device.',
                );
              }
            }
          });
          if (mounted) setState(() => _busy = false);
        }

        return ExplorePage(
          title: 'Tasbih',
          child: LayoutBuilder(
            builder: (context, constraints) => CustomScrollView(
              key: const PageStorageKey('tasbih-tree-scroll'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ExploreSyncStatus(store: store),
                        TextFormField(
                          controller: _label,
                          maxLength: 80,
                          onChanged: (_) => _labelEdited = true,
                          decoration: const InputDecoration(
                            labelText: 'Dhikr or personal label',
                            counterText: '',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                          onFieldSubmitted: (v) =>
                              exploreAction(context, () async {
                                if (_busy) return;
                                if (v.trim().isEmpty) {
                                  throw StateError(
                                    'Enter a dhikr or personal label first.',
                                  );
                                }
                                await updateSettings({'label': v.trim()});
                                if (mounted && _label.text.trim() == v.trim()) {
                                  setState(() => _labelEdited = false);
                                }
                              }),
                        ),
                        const SizedBox(height: 10),
                        AppButtonGroup(
                          axis: AppButtonGroup.forWidth(
                            context,
                            constraints.maxWidth,
                            minimum: 260,
                          ),
                          children: [
                            for (final value in [33, 100])
                              _TasbihGoalButton(
                                key: ValueKey('tasbih-goal-$value'),
                                label: '$value',
                                semanticLabel: '$value repetitions',
                                selected: target == value,
                                onPressed: () =>
                                    updateSettings({'target': value}),
                              ),
                            _TasbihGoalButton(
                              key: const ValueKey('tasbih-goal-custom'),
                              label: target != 33 && target != 100
                                  ? '$target'
                                  : 'Custom',
                              semanticLabel:
                                  'Custom target, $target repetitions',
                              selected: target != 33 && target != 100,
                              onPressed: () async {
                                if (_busy) return;
                                final value = await _pickTarget(target);
                                if (value != null && mounted) {
                                  await updateSettings({'target': value});
                                }
                              },
                            ),
                          ],
                        ),
                        SizedBox(
                          height: (constraints.maxHeight - 326).clamp(220, 520),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: TasbihTree(
                                key: const ValueKey('tasbih-tree'),
                                count: count,
                                target: target,
                                onTap: _busy ? null : () => changeCount(1),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          count >= target
                              ? '$count / $target · Target reached'
                              : '$count / $target · Tap the tree to count',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.labelLarge(context),
                        ),
                        const SizedBox(height: 6),
                        AppButtonGroup(
                          axis: AppButtonGroup.forWidth(
                            context,
                            constraints.maxWidth,
                            minimum: 280,
                          ),
                          children: [
                            OutlinedButton.icon(
                              onPressed: count == 0 || _busy
                                  ? null
                                  : () => changeCount(-1),
                              icon: const Icon(Icons.undo_rounded, size: 18),
                              label: const Text('Undo'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () async {
                                      final reset = await confirmAction(
                                        context,
                                        title: 'Start a new session?',
                                        message:
                                            'Your current session will remain in your history.',
                                        confirm: 'New session',
                                      );
                                      if (reset == true && mounted) {
                                        await updateSettings({
                                          'session': const Uuid().v4(),
                                        });
                                      }
                                    },
                              icon: const Icon(
                                Icons.restart_alt_rounded,
                                size: 18,
                              ),
                              label: const Text('New session'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        _section(
                          context,
                          'tasbih-settings',
                          Icons.tune_rounded,
                          'Counter settings',
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Vibration'),
                              subtitle: const Text(
                                'Uses your phone’s touch-vibration setting.',
                              ),
                              value: settings['haptic'] != false,
                              onChanged: (v) => updateSettings({'haptic': v}),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                'Your target is a personal counting goal, not a prescribed religious count.',
                                style: AppTextStyles.bodySmall(context),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _section(
                          context,
                          'tasbih-history',
                          Icons.history_rounded,
                          'Saved sessions (${history.length})',
                          children: [
                            if (history.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  'Your counting sessions will appear here.',
                                ),
                              ),
                            for (final row in history)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  (row['value'] as Map)['label'] as String? ??
                                      'Tasbih',
                                ),
                                subtitle: Text(
                                  (row['updated_at'] as String? ?? '')
                                      .split('T')
                                      .first,
                                ),
                                trailing: Text(
                                  '${(row['value'] as Map)['count'] ?? 0}',
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _section(
    BuildContext context,
    String key,
    IconData icon,
    String title, {
    required List<Widget> children,
  }) {
    const padding = EdgeInsets.symmetric(horizontal: 12);
    final border = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    return ExpansionTile(
      key: ValueKey(key),
      dense: true,
      minTileHeight: 52,
      tilePadding: padding,
      childrenPadding: padding,
      backgroundColor: AppColors.surfaceLight,
      collapsedBackgroundColor: AppColors.surfaceLight,
      shape: border,
      collapsedShape: border,
      leading: Icon(icon, color: AppColors.primary, size: 20),
      title: Text(title, style: AppTextStyles.labelLarge(context)),
      children: children,
    );
  }
}

class _TasbihGoalButton extends StatelessWidget {
  const _TasbihGoalButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.selected,
    required this.onPressed,
  });

  final String label, semanticLabel;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: Tooltip(
      message: semanticLabel.startsWith('Custom')
          ? 'Set a custom target'
          : 'Count to $label',
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          backgroundColor: selected
              ? AppColors.primary
              : AppColors.surfaceLight,
          foregroundColor: selected ? Colors.white : AppColors.primaryDark,
          side: selected
              ? BorderSide.none
              : const BorderSide(color: AppColors.borderDefault),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          animationDuration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          semanticsLabel: semanticLabel,
          style: TextStyle(
            fontSize: label == 'Custom' ? 16 : 22,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}
