import 'package:flutter/material.dart';
import '../../../shared/index.dart';
import '../services/explore_catalog.dart';
import 'devotions_screen.dart';
import 'explore_widgets.dart';
import 'explore_visuals.dart';
import 'quran_screen.dart';

class SalahScreen extends StatefulWidget {
  const SalahScreen({required this.catalog, super.key});
  final ExploreCatalog catalog;
  static const _wudu = [
    (
      'Intention and Bismillah',
      'Begin with the intention of purification in your heart and say Bismillah. These are sunnah in Hanafi wudu.',
    ),
    (
      'Hands, mouth and nose',
      'Wash the hands up to the wrists three times. Rinse the mouth and gently draw water into and clean the nose, three times each. These are sunnah actions.',
    ),
    (
      'Face',
      'Wash the whole face, from the usual hairline to the chin and from ear to ear. Washing it once is obligatory; three washes are sunnah.',
    ),
    (
      'Arms',
      'Wash each hand and arm including the elbow. Begin with the right. One complete wash is obligatory; three are sunnah.',
    ),
    (
      'Head and ears',
      'With wet hands wipe the head once. In the Hanafi school wiping at least a quarter of the head is obligatory; wiping the whole head and the ears is sunnah.',
    ),
    (
      'Feet',
      'Wash both feet including the ankles and between the toes, beginning with the right. One complete wash is obligatory; three are sunnah.',
    ),
    (
      'Complete your wudu',
      'Ensure water reaches all required skin and nothing blocks it. Say the supplication after wudu. Passing urine, stool or wind invalidates wudu; other cases such as bleeding or sleep have Hanafi details to learn from your teacher.',
    ),
  ];
  static const _prayer = [
    (
      'Prepare',
      'The prayer time must have begun. Have wudu, use clean clothing and a clean place, cover the required parts of the body, face the Qibla, and intend the prayer in your heart.',
    ),
    (
      'Opening takbir · Farḍ',
      'Stand if able and say Allahu akbar. Raising and folding the hands are sunnah. Usual Hanafi teaching places a man’s hands below the navel and a woman’s hands on the chest.',
    ),
    (
      'Standing and recitation',
      'Read the opening praise, seek Allah’s protection and say Bismillah. Recite Al-Fatihah and an additional surah in the first two rakahs of an obligatory prayer. In its later rakahs read Al-Fatihah. When following an imam, Hanafi followers listen and do not recite Quran behind him.',
    ),
    (
      'Ruku · Farḍ',
      'Say Allahu akbar and bow. A man normally keeps his back level with hands on the knees; Hanafi women’s posture is more compact. Say Subhana rabbiyal-azim three times as sunnah.',
    ),
    (
      'Stand upright · Wājib',
      'Rise calmly until standing straight. When praying alone say Sami‘Allahu liman hamidah and Rabbana lakal-hamd; a follower says the praise after the imam’s announcement.',
    ),
    (
      'First sujud · Farḍ',
      'Say Allahu akbar and prostrate with the forehead and nose, hands, knees and toes in their proper places. Say Subhana rabbiyal-a‘la three times as sunnah. Hanafi women keep a compact posture; men keep their arms away from the sides when space permits.',
    ),
    (
      'Sit, then make the second sujud',
      'Sit upright and pause calmly between prostrations, then make a second sujud. Each rakah contains two prostrations. Do not rush the transitions.',
    ),
    (
      'Continue the rakahs',
      'Stand for the next rakah. After the second rakah, sit and read At-tahiyyat. In a three- or four-rakah prayer then stand to complete the remaining rakahs.',
    ),
    (
      'Final sitting',
      'After the final rakah, sit for At-tahiyyat, salawat and a supplication. The final sitting for the required duration is farḍ; At-tahiyyat is wājib. Salawat and the concluding supplication are sunnah.',
    ),
    (
      'Salam · Wājib',
      'End the prayer by saying As-salamu alaykum wa rahmatullah, turning to the right and then the left. Afterward you may read the after-salah adhkar.',
    ),
  ];
  @override
  State<SalahScreen> createState() => _SalahScreenState();
}

class _SalahScreenState extends State<SalahScreen> {
  int _section = 0;
  final _steps = [0, 0];
  bool _allSteps = false;
  final _scroll = ScrollController();

  static const _recitations = [
    (16, 28, 'Opening praise'),
    (17, 33, 'Ruku'),
    (18, 38, 'Rising from ruku'),
    (18, 39, 'Praise after ruku'),
    (19, 41, 'Sujud'),
    (20, 48, 'Between prostrations'),
    (22, 52, 'At-tahiyyat'),
    (23, 53, 'Salawat'),
    (24, 57, 'Supplication before salam'),
    (32, 118, 'A transmitted Qunut supplication'),
  ];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _selectSection(int value) {
    setState(() {
      _section = value;
      _allSteps = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _setAllSteps(bool value) {
    setState(() => _allSteps = value);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _openRecitation((int, int, String) entry) => openExplore(
    context,
    DuaScreen(
      catalog: widget.catalog,
      item: {
        ...widget.catalog
            .items(entry.$1)
            .firstWhere((i) => i['id'] == entry.$2),
        'title': entry.$3,
      },
    ),
  );

  Widget _recitation((int, int, String) entry) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: ExploreFeatureTile(
      compact: true,
      title: entry.$3,
      subtitle: 'Read, listen and learn',
      icon: Icons.record_voice_over_outlined,
      onTap: () => _openRecitation(entry),
    ),
  );

  Widget _fatihah() => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: ExploreFeatureTile(
      compact: true,
      title: 'Al-Fatihah',
      subtitle: 'Quran · opening chapter',
      icon: Icons.menu_book_outlined,
      onTap: () => openExplore(
        context,
        QuranReader(catalog: widget.catalog, surahId: 1),
      ),
    ),
  );

  List<int> _recitationsForStep(int step) => switch (step) {
    2 => [0],
    3 => [1],
    4 => [2, 3],
    5 => [4],
    6 => [5],
    8 => [6, 7, 8],
    _ => [],
  };

  Widget _guidedSteps(BuildContext context) {
    final prayer = _section == 1;
    final steps = prayer ? SalahScreen._prayer : SalahScreen._wudu;
    final index = _steps[_section];
    final step = steps[index];
    return Container(
      key: ValueKey(prayer ? 'salah-guide' : 'wudu-guide'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Step ${index + 1} of ${steps.length}',
                  key: const ValueKey('guide-step-position'),
                  style: AppTextStyles.labelLarge(context),
                ),
              ),
              Text(step.$1, style: AppTextStyles.titleLarge(context)),
            ],
          ),
          const SizedBox(height: 16),
          if (prayer)
            _PostureExample(step: index)
          else
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                const [
                  Icons.spa_outlined,
                  Icons.wash_outlined,
                  Icons.face_outlined,
                  Icons.pan_tool_outlined,
                  Icons.water_drop_outlined,
                  Icons.directions_walk_outlined,
                  Icons.check_circle_outline,
                ][index],
                size: 64,
                color: AppColors.primary,
                semanticLabel: step.$1,
              ),
            ),
          const SizedBox(height: 18),
          Text(
            step.$2,
            key: const ValueKey('guide-step-description'),
            style: AppTextStyles.bodyLarge(context).copyWith(height: 1.55),
          ),
          if (prayer && index == 2) ...[const SizedBox(height: 16), _fatihah()],
          for (final recitation
              in prayer ? _recitationsForStep(index) : <int>[]) ...[
            const SizedBox(height: 8),
            _recitation(_recitations[recitation]),
          ],
        ],
      ),
    );
  }

  void _changeStep(int direction) {
    setState(() => _steps[_section] += direction);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Widget _guideControls(BuildContext context) {
    final steps = _section == 1 ? SalahScreen._prayer : SalahScreen._wudu;
    final index = _steps[_section];
    final raisedNavigation =
        !AppMainNavigationRail.usesRail(MediaQuery.sizeOf(context)) &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    return Material(
      color: AppColors.appBackground,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          16 +
              (raisedNavigation
                  ? FloatingNotchedNavigationBar.raisedAreaHeight
                  : 0),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_allSteps)
              OutlinedButton.icon(
                onPressed: () => _setAllSteps(false),
                icon: const Icon(Icons.view_carousel_outlined),
                label: const Text('Guided mode'),
              )
            else ...[
              StepProgressBar(
                key: ValueKey(_section),
                value: (index + 1) / steps.length,
                borderRadius: BorderRadius.circular(4),
                semanticsLabel: 'Step ${index + 1} of ${steps.length}',
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const ValueKey('guide-view-all'),
                  onPressed: () => _setAllSteps(true),
                  child: const Text('View all steps'),
                ),
              ),
              LayoutBuilder(
                builder: (context, bounds) {
                  final stacked =
                      bounds.maxWidth < 280 ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.5;
                  final back = OutlinedButton.icon(
                    key: const ValueKey('guide-back-step'),
                    onPressed: index == 0 ? null : () => _changeStep(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: const Text('Back'),
                  );
                  final next = FilledButton.icon(
                    key: const ValueKey('guide-next-step'),
                    onPressed: index == steps.length - 1
                        ? null
                        : () => _changeStep(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                    label: const Text('Next step'),
                  );
                  return stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [back, const SizedBox(height: 8), next],
                        )
                      : Row(
                          children: [
                            Expanded(child: back),
                            const SizedBox(width: 10),
                            Expanded(child: next),
                          ],
                        );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ExplorePage(
    title: 'Salah Guide',
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final section in [
                        (0, 'Wudu'),
                        (1, 'Salah'),
                        (2, 'Recitations'),
                      ])
                        ChoiceChip(
                          label: Text(section.$2),
                          selected: _section == section.$1,
                          onSelected: (_) => _selectSection(section.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_section < 2 && !_allSteps) _guidedSteps(context),
                  if (_section < 2 && _allSteps) ...[
                    Text(
                      _section == 0
                          ? 'Step-by-step wudu'
                          : 'Step-by-step salah',
                      style: AppTextStyles.titleLarge(context),
                    ),
                    const SizedBox(height: 16),
                    for (final (index, step)
                        in (_section == 0
                                ? SalahScreen._wudu
                                : SalahScreen._prayer)
                            .indexed)
                      _GuideStep(
                        number: index + 1,
                        title: step.$1,
                        description: step.$2,
                      ),
                  ],
                  if (_section == 2) ...[
                    Text(
                      'Listen and learn the recitations',
                      style: AppTextStyles.titleLarge(context),
                    ),
                    const SizedBox(height: 12),
                    _fatihah(),
                    for (final entry in _recitations) _recitation(entry),
                  ],
                  const SizedBox(height: 18),
                  const Text(
                    'A Hanafi guide. Learn the movements with a qualified teacher, especially when praying with illness or disability.',
                  ),
                  const SizedBox(height: 12),
                  const ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('Understand the prayer terms'),
                    children: [
                      Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Farḍ means obligatory, wājib means necessary, and sunnah means a prophetic practice.',
                        ),
                      ),
                    ],
                  ),
                  if (_section == 1) ...[
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Posture examples and daily rakahs'),
                      children: [
                        Semantics(
                          image: true,
                          label:
                              'Four posture examples: standing, bowing, prostrating and sitting.',
                          child: Image.asset(
                            'assets/explore/salah-postures.webp',
                          ),
                        ),
                        const Text(
                          'Top: standing and bowing. Bottom: prostration and sitting. Follow the step instructions for each posture.',
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Daily obligatory rakahs',
                          style: AppTextStyles.titleLarge(context),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final prayer in [
                              'Fajr · 2',
                              'Dhuhr · 4',
                              'Asr · 4',
                              'Maghrib · 3',
                              'Isha · 4',
                            ])
                              Chip(label: Text(prayer)),
                          ],
                        ),
                      ],
                    ),
                    const ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text('Hanafi Witr · 3 rakahs'),
                      children: [
                        Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: Text(
                            'Witr is wājib in the Hanafi school. Pray three rakahs with one salam at the end, sitting for At-tahiyyat after the second. Recite Al-Fatihah and an additional surah in each rakah. In the third rakah, after recitation and before ruku, say Allahu akbar, raise and fold the hands, and read Qunut. Then complete ruku, the two prostrations and the final sitting. Ask your teacher about forgetfulness, joining an imam, or missed prayers.',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (_section < 2) _guideControls(context),
          ],
        ),
      ),
    ),
  );
}

class _PostureExample extends StatelessWidget {
  const _PostureExample({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final (alignment, label) = switch (step) {
      3 => (Alignment.topRight, 'Bowing'),
      5 => (Alignment.bottomLeft, 'Prostrating'),
      6 || 8 || 9 => (Alignment.bottomRight, 'Sitting'),
      _ => (Alignment.topLeft, 'Standing'),
    };
    return Semantics(
      image: true,
      label: 'Posture example: $label',
      child: LayoutBuilder(
        builder: (context, bounds) => SizedBox(
          height: bounds.maxWidth / 1.5,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: OverflowBox(
              alignment: alignment,
              minWidth: bounds.maxWidth * 2,
              maxWidth: bounds.maxWidth * 2,
              minHeight: bounds.maxWidth * 4 / 3,
              maxHeight: bounds.maxWidth * 4 / 3,
              child: Image.asset(
                'assets/explore/salah-postures.webp',
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.number,
    required this.title,
    required this.description,
  });
  final int number;
  final String title, description;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$number. $title', style: AppTextStyles.titleMedium(context)),
          const SizedBox(height: 8),
          Text(
            description,
            style: AppTextStyles.bodyMedium(context).copyWith(height: 1.55),
          ),
        ],
      ),
    ),
  );
}
