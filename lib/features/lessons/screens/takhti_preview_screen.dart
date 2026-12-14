import '../../../shared/widgets/action_feedback.dart';
import '../services/playback_audio_format.dart';
import '../../../core/learning_date.dart';
import '../../../shared/widgets/layout/courtyard_home_header.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audioplayers/audioplayers.dart';
import '../../../app/app_navigation.dart';
import '../../family/models/child_profile.dart';
import '../../family/models/study_plan_item.dart';
import '../data/practice_catalog.dart';
import '../models/focused_practice_launch.dart';
import '../models/learner_curriculum.dart';
import '../models/lesson_launch.dart';
import '../models/qari_guide.dart';
import '../models/takhti_page.dart';
import 'focused_practice_screen.dart';
import 'lesson_content_screen.dart';
import '../../auth/view_models/auth_view_models.dart';

class TakhtiPreviewScreen extends ConsumerStatefulWidget {
  const TakhtiPreviewScreen({required this.launch, super.key});
  final TakhtiPreviewLaunch launch;
  @override
  ConsumerState<TakhtiPreviewScreen> createState() => _PreviewState();
}

class _PreviewState extends ConsumerState<TakhtiPreviewScreen> {
  AudioPlayer? _player;
  String? _loading;
  int _playRequest = 0;
  bool get _reviewTap => ref.read(isDeveloperAccountProvider);
  bool _hasAudioForCell(TakhtiCell cell) =>
      catalogReferenceAudioAsset(widget.launch.takhtiNumber, cell.id) != null;

  String get _key =>
      '${widget.launch.childId}/${widget.launch.takhtiNumber}/preview';
  @override
  void dispose() {
    _playRequest++;
    unawaited(_player?.dispose());
    super.dispose();
  }

  Future<void> _listen(TakhtiCell cell) async {
    final asset = catalogReferenceAudioAsset(
      widget.launch.takhtiNumber,
      cell.id,
    );
    if (asset == null) return;
    final request = ++_playRequest;
    setState(() => _loading = cell.id);
    try {
      final data = await rootBundle.load(asset);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (!mounted || request != _playRequest) return;
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.play(
        BytesSource(bytes, mimeType: playbackAudioMimeType(bytes)),
      );
    } catch (_) {
      if (mounted && request == _playRequest) {
        showAppMessage(
          context,
          'Reference audio could not be played. Try again.',
        );
      }
    } finally {
      if (mounted && request == _playRequest) setState(() => _loading = null);
    }
  }

  void _openReview(TakhtiCell cell) {
    if (!_reviewTap) return;
    final items = catalogPracticeItems(
      widget.launch.takhtiNumber,
    ).map((item) => item.copyWith(developerUnlocked: true)).toList();
    final index = items.indexWhere((item) => item.lessonId == cell.id);
    if (index < 0) return;
    final launch = FocusedPracticeLaunch(
      lessonLaunch: LessonLaunch(
        childId: widget.launch.childId,
        studyPlanItemId: 'development-review',
        takhtiNumber: widget.launch.takhtiNumber,
        lessonDate: LearningDate.today(),
        status: StudyPlanItemStatus.scheduled,
      ),
      practiceItems: items,
      selectedIndex: index,
      currentIndex: index,
      childName: 'Learner',
      learningPace: LearningPace.standard,
      qariGuide: QariGuide.tumazir,
      masteryThreshold: 80,
      maxAttempts: 3,
      purpose: PracticePurpose.modelReview,
    );
    Navigator.of(context).push<FocusedPracticeOutcome>(
      MaterialPageRoute<FocusedPracticeOutcome>(
        builder: (_) => FocusedPracticeScreen(launch: launch),
      ),
    );
  }

  void _changePage(int value) {
    _playRequest++;
    unawaited(_player?.stop());
    setState(() => _loading = null);
    ref.read(takhtiPageStateProvider.notifier).save(_key, value);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(isDeveloperAccountProvider);
    final pages = catalogTakhtiPages(widget.launch.takhtiNumber);
    if (pages.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('Takhti is unavailable.')),
      );
    }
    final hasReferenceAudio = pages.any(
      (page) => page.rows.any((row) => row.cells.any(_hasAudioForCell)),
    );
    final index = (ref.watch(takhtiPageStateProvider)[_key] ?? 0).clamp(
      0,
      pages.length - 1,
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: BrandedPageTitle.toolbarHeight(context),
        title: BrandedPageTitle(
          'Takhti ${widget.launch.takhtiNumber} · Preview',
        ),
      ),
      body: ListView(
        primary: false,
        key: PageStorageKey('$_key/$index'),
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _reviewTap
                ? hasReferenceAudio
                      ? 'Development review · Tap a word to open its recording and model check. No progress is saved.'
                      : 'Development review · Tap a word. Audio and progress are paused.'
                : hasReferenceAudio
                ? 'Preview · Tap to listen. No progress is saved.'
                : 'Preview · Recordings are not available yet. No progress is saved.',
          ),
          if (_loading != null) const LinearProgressIndicator(),
          const SizedBox(height: 12),
          TakhtiTwoItemGrid(
            page: pages[index],
            title: 'Takhti ${widget.launch.takhtiNumber}',
            subtitle: 'Page ${index + 1} of ${pages.length}',
            takhtiNumber: widget.launch.takhtiNumber,
            isPreview: true,
            previewActionLabel: _reviewTap ? 'Review word' : null,
            canPreview: _reviewTap ? null : _hasAudioForCell,
            onPreviewTap: _reviewTap
                ? _openReview
                : hasReferenceAudio && _loading == null
                ? _listen
                : null,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(12),
        child: Row(
          children: [
            IconButton.filledTonal(
              tooltip: 'Previous page',
              onPressed: index > 0 ? () => _changePage(index - 1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(
                heightFactor: 1,
                child: Text('Page ${index + 1} of ${pages.length}'),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Next page',
              onPressed: index + 1 < pages.length
                  ? () => _changePage(index + 1)
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}
