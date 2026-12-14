import 'dart:async';
import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/index.dart';
import '../services/explore_catalog.dart';
import '../services/explore_store.dart';
import '../services/explore_audio.dart';
import 'explore_widgets.dart';
import 'explore_visuals.dart';

class QuranScreen extends StatefulWidget {
  const QuranScreen({required this.catalog, super.key});
  final ExploreCatalog catalog;
  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  final _libraryScroll = ScrollController();
  final _searchFocus = FocusNode();
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _juz = false;
  final _matches =
      <({Map<String, dynamic> surah, int ayah, String text, bool rtl})>[];
  // Start preparing text during the typing debounce. Yield between batches so
  // opening the keyboard and subsequent keystrokes can still render.
  final _normalized = Map<Map<String, dynamic>, List<String>>.identity();
  Future<void>? _indexing;
  static final _ayahReference = RegExp(r'^(\d{1,3})\s*:\s*(\d{1,3})$');
  static final _referencePrefix = RegExp(r'^\d{1,3}\s*:?$');
  static final _localDigits = RegExp('[٠-٩۰-۹]');
  static const _languages = ['ar', 'ur', 'en'];

  Future<void> _prepareSearch(ExploreCatalog catalog) async {
    final slice = Stopwatch()..start();
    for (final surah in catalog.surahs) {
      final fields = <String>[
        for (final ayah in surah['ayahs'] as List)
          for (final language in _languages) ayah[language] as String,
      ];
      // Normalize a surah in one pass. Embedded delimiters in future text
      // fall back to field-by-field normalization to preserve verse boundaries.
      final folded = ExploreCatalog.searchable(
        fields.join('\x00'),
      ).split('\x00');
      _normalized[surah] = folded.length == fields.length
          ? folded
          : fields.map(ExploreCatalog.searchable).toList();
      if (slice.elapsedMicroseconds >= 5000) {
        await Future<void>.delayed(Duration.zero);
        if (!mounted || widget.catalog != catalog) return;
        slice.reset();
      }
    }
  }

  @override
  void didUpdateWidget(QuranScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.catalog != oldWidget.catalog) {
      _normalized.clear();
      _indexing = null;
      _matches.clear();
      _query = '';
      _find(_search.text);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _libraryScroll.dispose();
    _searchFocus.dispose();
    _search.dispose();
    super.dispose();
  }

  void _find(String value) {
    _debounce?.cancel();
    final query = ExploreCatalog.searchable(value.trim());
    // Arabic-Indic and Eastern Arabic-Indic digits share the same low nibble.
    final digits = query.replaceAllMapped(
      _localDigits,
      (m) => (m[0]!.codeUnitAt(0) & 15).toString(),
    );
    final reference = _ayahReference.firstMatch(digits);
    final catalog = widget.catalog;
    if (query.isEmpty || reference != null) {
      _matches.clear();
      if (reference != null) {
        final chapter = int.parse(reference[1]!);
        final verse = int.parse(reference[2]!);
        final surah = catalog.surahs
            .where((s) => s['id'] == chapter)
            .firstOrNull;
        if (surah != null &&
            verse > 0 &&
            verse <= (surah['ayahs'] as List).length) {
          _matches.add((
            surah: surah,
            ayah: verse,
            text: surah['ayahs'][verse - 1]['ar'] as String,
            rtl: true,
          ));
        }
      }
      setState(() => _query = query);
      return;
    }
    // Give a partially typed reference time to finish before indexing every verse.
    final partial = _referencePrefix.hasMatch(digits);
    if (!partial) _indexing ??= _prepareSearch(catalog);
    final delay = partial || query.length == 1 ? 220 : 80;
    _debounce = Timer(Duration(milliseconds: delay), () async {
      await (_indexing ??= _prepareSearch(catalog));
      if (!mounted || widget.catalog != catalog || _search.text != value) {
        return;
      }
      _matches.clear();
      for (final surah in catalog.surahs) {
        final id = surah['id'] as int;
        final ayahs = (surah['ayahs'] as List).cast<Map<String, dynamic>>();
        final name = ExploreCatalog.searchable(
          '${surah['name']} ${surah['ar']} ${surah['meaning']} $id',
        );
        if (name.contains(query)) {
          _matches.add((
            surah: surah,
            ayah: 1,
            text: surah['meaning'] as String,
            rtl: false,
          ));
          continue;
        }
        final fields = _normalized[surah]!;
        var offset = 0;
        for (final ayah in ayahs) {
          for (var n = 0; n < _languages.length; n++) {
            if (fields[offset + n].contains(query)) {
              final language = _languages[n];
              final text = ayah[language] as String;
              _matches.add((
                surah: surah,
                ayah: ayah['id'] as int,
                text: text,
                rtl: language != 'en',
              ));
              break;
            }
          }
          offset += _languages.length;
        }
      }
      setState(() => _query = query);
    });
  }

  @override
  Widget build(BuildContext context) => ExplorePage(
    title: 'Quran',
    actions: [
      IconButton(
        tooltip: 'Search Quran',
        icon: const Icon(Icons.search),
        onPressed: () {
          _libraryScroll.jumpTo(0);
          _searchFocus.requestFocus();
        },
      ),
    ],
    child: CustomScrollView(
      controller: _libraryScroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _search,
                  focusNode: _searchFocus,
                  onChanged: _find,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    labelText: 'Search the Quran',
                    hintText: 'Surah, words or 2:255',
                    helperText: 'Arabic, Urdu or English',
                    suffixIcon: ValueListenableBuilder(
                      valueListenable: _search,
                      builder: (context, value, _) => value.text.isEmpty
                          ? const SizedBox.shrink()
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _search.clear();
                                _find('');
                              },
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (_query.isEmpty)
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Surahs')),
                      ButtonSegment(value: true, label: Text('Juz')),
                    ],
                    selected: {_juz},
                    onSelectionChanged: (v) => setState(() => _juz = v.first),
                  )
                else
                  Text(
                    '${_matches.length} results',
                    style: AppTextStyles.labelLarge(context),
                  ),
              ],
            ),
          ),
        ),
        if (_query.isNotEmpty && _matches.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: AppEmptyState(
                message:
                    'No matches. Try a surah name, a shorter phrase or an ayah reference such as 2:255.',
                actionLabel: 'Clear search',
                onAction: () {
                  _search.clear();
                  _find('');
                },
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.builder(
              itemCount: _query.isNotEmpty
                  ? _matches.length
                  : _juz
                  ? widget.catalog.juz.length
                  : widget.catalog.surahs.length,
              itemBuilder: (context, index) {
                final result = _query.isNotEmpty ? _matches[index] : null;
                final juz = _juz && result == null
                    ? widget.catalog.juz[index]
                    : null;
                final surah =
                    result?.surah ??
                    widget.catalog.surahs[juz == null
                        ? index
                        : (juz['surah'] as int) - 1];
                final ayah = result?.ayah ?? (juz?['ayah'] as int? ?? 1);
                final title = result != null
                    ? '${surah['name']} · ${surah['id']}:$ayah'
                    : _juz
                    ? 'Juz ${index + 1}'
                    : surah['name'] as String;
                final subtitle =
                    result?.text ??
                    (_juz
                        ? 'Starts at ${surah['name']} · Ayah $ayah'
                        : '${surah['meaning']} · ${(surah['ayahs'] as List).length} ayahs');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => openExplore(
                        context,
                        QuranReader(
                          catalog: widget.catalog,
                          surahId: surah['id'] as int,
                          initialAyah: ayah,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (result == null) ...[
                              _AyahSeal(label: '${index + 1}'),
                              const SizedBox(width: 14),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    title,
                                    style: AppTextStyles.titleMedium(context),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    subtitle,
                                    maxLines: result == null ? null : 3,
                                    overflow: result == null
                                        ? null
                                        : TextOverflow.ellipsis,
                                    textDirection: result?.rtl == true
                                        ? TextDirection.rtl
                                        : TextDirection.ltr,
                                    style: result?.rtl == true
                                        ? const TextStyle(
                                            fontFamily: 'NotoNaskhArabic',
                                            fontSize: 21,
                                            height: 1.6,
                                          )
                                        : AppTextStyles.bodyMedium(context),
                                  ),
                                  if (result == null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      surah['ar'] as String,
                                      textDirection: TextDirection.rtl,
                                      textAlign: TextAlign.start,
                                      style: const TextStyle(
                                        fontFamily: 'NotoNaskhArabic',
                                        fontSize: 24,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ),
  );
}

class QuranReader extends ConsumerStatefulWidget {
  const QuranReader({
    required this.catalog,
    required this.surahId,
    this.initialAyah = 1,
    super.key,
  });
  final ExploreCatalog catalog;
  final int surahId, initialAyah;
  @override
  ConsumerState<QuranReader> createState() => _QuranReaderState();
}

class _QuranReaderState extends ConsumerState<QuranReader> {
  List<ExploreTrack>? _ayahTracks, _surahTracks;
  late int _ayah;
  final _viewport = GlobalKey();
  final Map<int, GlobalKey> _verseKeys = {};
  final _scroll = ScrollController();
  int? _visibleAyah;
  String? _activeTrack;
  ({String id, bool continuous})? _playbackSelection;
  bool _openingAudio = false;
  bool _audioPlaying = false;
  StreamSubscription<MediaItem?>? _trackSubscription;
  StreamSubscription<PlaybackState>? _playbackSubscription;
  void _bindPlayer() {
    _trackSubscription?.cancel();
    _playbackSubscription?.cancel();
    final player = ExploreAudio.available.value;
    if (player == null) return;
    _playbackSubscription = player.playbackState.listen((state) {
      if (mounted && _audioPlaying != state.playing) {
        setState(() => _audioPlaying = state.playing);
      }
    });
    _trackSubscription = player.mediaItem.listen((item) {
      if (!mounted) return;
      var selection = _playbackSelection;
      if (!_openingAudio) {
        if (item == null || !item.id.startsWith('ayah-${widget.surahId}-')) {
          selection = null;
        } else if (selection?.continuous != true || !player.autoAdvance) {
          selection = (id: item.id, continuous: player.autoAdvance);
        }
      }
      if (_activeTrack != item?.id || _playbackSelection != selection) {
        setState(() {
          _activeTrack = item?.id;
          _playbackSelection = selection;
        });
      }
    });
  }

  bool get _valid =>
      widget.surahId >= 1 && widget.surahId <= widget.catalog.surahs.length;
  @override
  void initState() {
    super.initState();
    _ayah = _valid
        ? widget.initialAyah.clamp(
            1,
            (widget.catalog.surahs[widget.surahId - 1]['ayahs'] as List).length,
          )
        : 1;
    ExploreAudio.available.addListener(_bindPlayer);
    _bindPlayer();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(exploreStoreProvider).ready;
      if (mounted && _valid) _rememberVisible();
    });
  }

  @override
  void didUpdateWidget(QuranReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.catalog != oldWidget.catalog ||
        widget.surahId != oldWidget.surahId) {
      _ayahTracks = _surahTracks = null;
    }
  }

  @override
  void dispose() {
    ExploreAudio.available.removeListener(_bindPlayer);
    _trackSubscription?.cancel();
    _playbackSubscription?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _rememberVisible() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final viewport = _viewport.currentContext?.findRenderObject() as RenderBox?;
    if (viewport == null || !viewport.hasSize) return;
    final top = viewport.localToGlobal(Offset.zero).dy;
    for (final entry
        in _verseKeys.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key))) {
      final box = entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y + box.size.height > top + 24 && y < top + viewport.size.height) {
        _visibleAyah = entry.key;
        final store = ref.read(exploreStoreProvider);
        final saved = store.value('reading', 'quran');
        if (saved['surah'] != widget.surahId || saved['ayah'] != entry.key) {
          unawaited(
            exploreAction(
              context,
              () => store.change('reading', 'quran', {
                'surah': widget.surahId,
                'ayah': entry.key,
              }),
            ),
          );
        }
        break;
      }
    }
  }

  void _jump(int value) {
    setState(() {
      _ayah = value;
      _visibleAyah = value;
      _verseKeys.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) => _rememberVisible());
  }

  Future<void> _settings(ExploreStore store) async {
    final preferences = store.value('preferences', 'reader');
    var language = preferences['language'] as String? ?? 'ur';
    var size = (preferences['size'] as num? ?? 30).toDouble().clamp(24.0, 44.0);
    var busy = false;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Reading settings',
                  style: AppTextStyles.titleLarge(context),
                ),
                const SizedBox(height: 18),
                const Text('Translation'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in {
                      'ur': 'Urdu',
                      'en': 'English',
                      'both': 'Both',
                      'none': 'Arabic only',
                    }.entries)
                      ChoiceChip(
                        label: Text(option.value),
                        selected: language == option.key,
                        onSelected: busy
                            ? null
                            : (_) => update(() => language = option.key),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Arabic text size · ${size.round()}'),
                Slider(
                  value: size,
                  min: 24,
                  max: 44,
                  divisions: 10,
                  label: '${size.round()}',
                  semanticFormatterCallback: (v) =>
                      'Arabic text size ${v.round()}',
                  onChanged: busy ? null : (v) => update(() => size = v),
                ),
                Text(
                  widget.catalog.surahs[0]['ayahs'][0]['ar'] as String,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'NotoNaskhArabic',
                    fontSize: size,
                    height: 1.8,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          update(() => busy = true);
                          await exploreAction(sheetContext, () async {
                            await store.change('preferences', 'reader', {
                              ...preferences,
                              'language': language,
                              'size': size,
                            });
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              final anchor =
                                  _verseKeys[_visibleAyah]?.currentContext;
                              if (mounted && anchor != null) {
                                Scrollable.ensureVisible(anchor);
                              }
                            });
                          });
                          if (sheetContext.mounted) update(() => busy = false);
                        },
                  child: Text(busy ? 'Saving…' : 'Apply settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _playAyah(
    List<ExploreTrack> queue,
    int index,
    ExploreStore store, {
    required bool continuous,
  }) async {
    final selection = (id: queue[index].id, continuous: continuous);
    if (_openingAudio) {
      if (_playbackSelection == selection) {
        setState(() => _playbackSelection = null);
        await exploreAction(context, () async {
          await ExploreAudio.available.value?.stop();
        });
      }
      return;
    }
    final stop = _audioPlaying && _playbackSelection == selection;
    setState(() {
      _openingAudio = true;
      _playbackSelection = stop ? null : selection;
    });
    await exploreAction(context, () async {
      try {
        final player = await ExploreAudio.instance();
        if (!stop && _playbackSelection != selection) return;
        if (stop) {
          await player.stop();
          return;
        }
        player.onCheckpoint = (track, position) => store.change(
          'reading',
          'audio',
          {'track': track.id, 'position': position.inMilliseconds},
        );
        await player.open(queue, index, autoAdvance: continuous);
      } catch (_) {
        if (stop || _playbackSelection == selection) {
          if (mounted) setState(() => _playbackSelection = null);
          rethrow;
        }
      }
    });
    if (mounted) setState(() => _openingAudio = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_valid) {
      return const ExplorePage(
        title: 'Quran',
        child: Center(
          child: AppEmptyState(
            message:
                'This surah is unavailable. Go back and choose a surah from the Quran.',
          ),
        ),
      );
    }
    final store = ref.watch(exploreStoreProvider);
    final surah = widget.catalog.surahs[widget.surahId - 1];
    final ayahs = (surah['ayahs'] as List).cast<Map<String, dynamic>>();
    final surahTracks = _surahTracks ??= widget.catalog.surahs
        .map(ExploreTrack.surah)
        .toList();
    final queue = _ayahTracks ??= ayahs
        .map((a) => ExploreTrack.ayah(surah, a['id'] as int))
        .toList();
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final prefs = store.value('preferences', 'reader');
        final selected = prefs['language'];
        final language = ['ur', 'en', 'both', 'none'].contains(selected)
            ? selected
            : 'ur';
        final size = (prefs['size'] as num? ?? 30).toDouble().clamp(24.0, 44.0);
        return ExplorePage(
          title: surah['name'] as String,
          actions: [
            IconButton(
              tooltip: 'Reading settings',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => _settings(store),
            ),
          ],
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: NotificationListener<ScrollEndNotification>(
                onNotification: (_) {
                  _rememberVisible();
                  return false;
                },
                child: ListView.builder(
                  key: _viewport,
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                  itemCount: ayahs.length - _ayah + 2,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ExploreSyncStatus(store: store),
                          Text(
                            '${surah['meaning']} · ${ayahs.length} ayahs',
                            key: const ValueKey('quran-reader-context'),
                            style: AppTextStyles.bodyMedium(context),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final selected =
                                      await showModalBottomSheet<int>(
                                        context: context,
                                        useSafeArea: true,
                                        showDragHandle: true,
                                        builder: (_) => _AyahPicker(
                                          count: ayahs.length,
                                          selected: _ayah,
                                        ),
                                      );
                                  if (mounted && selected != null) {
                                    _jump(selected);
                                  }
                                },
                                icon: const Icon(Icons.unfold_more_rounded),
                                label: Text('Ayah $_ayah'),
                              ),
                              ExploreAudioActions(
                                track: surahTracks[widget.surahId - 1],
                                queue: surahTracks,
                                index: widget.surahId - 1,
                                store: store,
                                label: 'Full surah',
                                autoAdvance: false,
                              ),
                            ],
                          ),
                          if (_ayah > 1)
                            ExploreOutlinedAction(
                              label: 'Show earlier ayahs',
                              icon: Icons.keyboard_arrow_up,
                              onPressed: () => _jump(1),
                            ),
                          const SizedBox(height: 14),
                        ],
                      );
                    }
                    final ayah = ayahs[index + _ayah - 2];
                    final id = ayah['id'] as int;
                    final key = 'quran:${widget.surahId}:$id';
                    final active =
                        _audioPlaying && _activeTrack == queue[id - 1].id;
                    final singleSelected =
                        _audioPlaying &&
                        _playbackSelection ==
                            (id: queue[id - 1].id, continuous: false);
                    final continuousSelected =
                        _audioPlaying &&
                        _playbackSelection ==
                            (id: queue[id - 1].id, continuous: true);
                    final notes = [
                      if (language == 'ur' || language == 'both')
                        (
                          text: (ayah['ur_notes'] as String? ?? '').trim(),
                          rtl: true,
                        ),
                      if (language == 'en' || language == 'both')
                        (
                          text: (ayah['en_notes'] as String? ?? '').trim(),
                          rtl: false,
                        ),
                    ].where((n) => n.text.isNotEmpty).toList();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: AnimatedContainer(
                        key: _verseKeys.putIfAbsent(id, GlobalKey.new),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: active
                                ? AppColors.primary
                                : AppColors.borderDefault,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ColoredBox(
                              color: active
                                  ? const Color(0xFFD8EDE3)
                                  : const Color(0xFFF3F8F5),
                              child: Padding(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  16,
                                  2,
                                  6,
                                  2,
                                ),
                                child: Row(
                                  children: [
                                    const DecoratedBox(
                                      decoration: ShapeDecoration(
                                        color: AppColors.primaryDark,
                                        shape: StarBorder(
                                          points: 8,
                                          innerRadiusRatio: .85,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Icon(
                                          Icons.menu_book_rounded,
                                          size: 16,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Semantics(
                                        header: true,
                                        child: Text(
                                          'Ayah ${widget.surahId}:$id',
                                          style:
                                              AppTextStyles.titleSmall(
                                                context,
                                              ).copyWith(
                                                color: AppColors.primaryDark,
                                              ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: store.saved(key)
                                          ? 'Remove bookmark'
                                          : 'Bookmark ayah',
                                      isSelected: store.saved(key),
                                      icon: const Icon(
                                        Icons.bookmark_outline_rounded,
                                      ),
                                      selectedIcon: const Icon(
                                        Icons.bookmark_rounded,
                                      ),
                                      color: AppColors.primaryDark,
                                      onPressed: () => exploreAction(
                                        context,
                                        () => store.toggleSaved(
                                          key,
                                          '${surah['name']} · ${widget.surahId}:$id',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (id == 1 &&
                                      surah['bismillah'] is String) ...[
                                    Semantics(
                                      label: 'Unnumbered opening Bismillah',
                                      child: Text(
                                        surah['bismillah'] as String,
                                        textDirection: TextDirection.rtl,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontFamily: 'NotoNaskhArabic',
                                          fontSize: 26,
                                          height: 1.8,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    const Divider(height: 28),
                                  ],
                                  SelectableText(
                                    ayah['ar'] as String,
                                    textDirection: TextDirection.rtl,
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontFamily: 'NotoNaskhArabic',
                                      fontSize: size,
                                      height: 1.9,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  if (language != 'none')
                                    const Divider(
                                      height: 24,
                                      color: AppColors.borderLight,
                                    ),
                                  if (language == 'ur' || language == 'both')
                                    Padding(
                                      padding: EdgeInsets.only(
                                        bottom: language == 'both' ? 12 : 0,
                                      ),
                                      child: SelectableText(
                                        ayah['ur'] as String,
                                        textDirection: TextDirection.rtl,
                                        style: const TextStyle(
                                          fontFamily: 'NotoNaskhArabic',
                                          fontSize: 21,
                                          height: 1.7,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  if (language == 'en' || language == 'both')
                                    SelectableText(
                                      ayah['en'] as String,
                                      style: AppTextStyles.bodyLarge(context),
                                    ),
                                  if (notes.isNotEmpty)
                                    Material(
                                      type: MaterialType.transparency,
                                      child: ExpansionTile(
                                        key: ValueKey('notes-$key-$language'),
                                        tilePadding: EdgeInsets.zero,
                                        title: const Text('Translation notes'),
                                        children: [
                                          for (final note in notes)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 12,
                                              ),
                                              child: SelectableText(
                                                note.text,
                                                textDirection: note.rtl
                                                    ? TextDirection.rtl
                                                    : TextDirection.ltr,
                                                style: note.rtl
                                                    ? const TextStyle(
                                                        fontFamily:
                                                            'NotoNaskhArabic',
                                                        fontSize: 19,
                                                        height: 1.7,
                                                      )
                                                    : AppTextStyles.bodyMedium(
                                                        context,
                                                      ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _AyahPlaybackAction(
                                        buttonKey: ValueKey(
                                          'ayah-play-${widget.surahId}-$id',
                                        ),
                                        tooltip:
                                            '${singleSelected ? 'Stop' : 'Play'} ayah ${widget.surahId}:$id',
                                        label: singleSelected
                                            ? 'Stop ayah'
                                            : 'Play ayah',
                                        icon: Icons.play_arrow_rounded,
                                        primary: true,
                                        selected: singleSelected,
                                        onPressed: () => _playAyah(
                                          queue,
                                          id - 1,
                                          store,
                                          continuous: false,
                                        ),
                                      ),
                                      _AyahPlaybackAction(
                                        buttonKey: ValueKey(
                                          'ayah-play-from-${widget.surahId}-$id',
                                        ),
                                        tooltip:
                                            '${continuousSelected ? 'Stop playing' : 'Play'} from here ${widget.surahId}:$id',
                                        label: continuousSelected
                                            ? 'Stop playback'
                                            : 'Play from here',
                                        icon: Icons.playlist_play_rounded,
                                        selected: continuousSelected,
                                        onPressed: () => _playAyah(
                                          queue,
                                          id - 1,
                                          store,
                                          continuous: true,
                                        ),
                                      ),
                                    ],
                                  ),
                                  _AyahFooter(
                                    readingAction: TextButton.icon(
                                      style: TextButton.styleFrom(
                                        alignment: Alignment.centerLeft,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                      ),
                                      onPressed: () => exploreAction(
                                        context,
                                        () async {
                                          await store.change(
                                            'reading',
                                            'quran',
                                            {
                                              'surah': widget.surahId,
                                              'ayah': id,
                                            },
                                          );
                                          if (context.mounted) {
                                            showAppMessage(
                                              context,
                                              'Reading position saved. Continue from Explore.',
                                            );
                                          }
                                        },
                                      ),
                                      icon: const Icon(
                                        Icons.book_outlined,
                                        size: 20,
                                      ),
                                      label: const Text(
                                        'Save reading position',
                                      ),
                                    ),
                                    downloadAction: ExploreAudioDownloadButton(
                                      key: ValueKey(
                                        'ayah-download-${widget.surahId}-$id',
                                      ),
                                      track: queue[id - 1],
                                      tooltip:
                                          'Download ayah ${widget.surahId}:$id',
                                    ),
                                  ),
                                  if (id == ayahs.length &&
                                      widget.surahId <
                                          widget.catalog.surahs.length) ...[
                                    const SizedBox(height: 12),
                                    FilledButton.tonalIcon(
                                      onPressed: () =>
                                          Navigator.of(context).pushReplacement(
                                            MaterialPageRoute<void>(
                                              builder: (_) => QuranReader(
                                                catalog: widget.catalog,
                                                surahId: widget.surahId + 1,
                                              ),
                                            ),
                                          ),
                                      icon: const Icon(
                                        Icons.arrow_forward_rounded,
                                      ),
                                      label: Text(
                                        'Next: ${widget.catalog.surahs[widget.surahId]['name']}',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AyahPicker extends StatefulWidget {
  const _AyahPicker({required this.count, required this.selected});
  final int count, selected;

  @override
  State<_AyahPicker> createState() => _AyahPickerState();
}

class _AyahPickerState extends State<_AyahPicker> {
  ScrollController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: LayoutBuilder(
      builder: (context, bounds) {
        final extent = 32 + MediaQuery.textScalerOf(context).scale(24);
        final offset = (widget.selected - .5) * extent - bounds.maxHeight / 2;
        final end = (widget.count * extent - bounds.maxHeight).clamp(
          0.0,
          double.infinity,
        );
        _controller ??= ScrollController(
          initialScrollOffset: offset.clamp(0.0, end),
        );
        return ListView.builder(
          controller: _controller,
          itemExtent: extent,
          itemCount: widget.count,
          itemBuilder: (context, index) {
            final selected = index + 1 == widget.selected;
            return ListTile(
              selected: selected,
              selectedTileColor: AppColors.primaryContainer,
              title: Text('Ayah ${index + 1}'),
              trailing: selected ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(context, index + 1),
            );
          },
        );
      },
    ),
  );
}

class _AyahSeal extends StatelessWidget {
  const _AyahSeal({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    final dimension =
        44 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.7);
    return Container(
      width: dimension,
      height: dimension,
      alignment: Alignment.center,
      decoration: const ShapeDecoration(
        color: AppColors.primaryContainer,
        shape: StarBorder(
          points: 8,
          innerRadiusRatio: .8,
          side: BorderSide(color: AppColors.borderDefault),
        ),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelLarge(
          context,
        ).copyWith(color: AppColors.primaryDark),
      ),
    );
  }
}

class _AyahPlaybackAction extends StatelessWidget {
  const _AyahPlaybackAction({
    required this.buttonKey,
    required this.tooltip,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
    this.primary = false,
  });

  final Key buttonKey;
  final String tooltip, label;
  final IconData icon;
  final bool selected, primary;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    key: buttonKey,
    tooltip: tooltip,
    isSelected: selected,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      backgroundColor: selected
          ? AppColors.primaryDark
          : primary
          ? AppColors.primaryContainer
          : Colors.transparent,
      foregroundColor: selected ? Colors.white : AppColors.primaryDark,
      side: BorderSide(
        color: selected ? AppColors.primaryDark : AppColors.borderLight,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    icon: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(selected ? Icons.stop_rounded : icon, size: 20),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _AyahFooter extends StatelessWidget {
  const _AyahFooter({
    required this.readingAction,
    required this.downloadAction,
  });
  final Widget readingAction, downloadAction;
  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > 1.3
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            readingAction,
            Align(alignment: Alignment.centerRight, child: downloadAction),
          ],
        )
      : Row(
          children: [
            Expanded(child: readingAction),
            downloadAction,
          ],
        );
}
