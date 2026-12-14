import '../../../shared/widgets/layout/courtyard_home_header.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/view_models/auth_view_models.dart';
import 'package:uuid/uuid.dart';
import '../../../shared/index.dart';
import '../data/practice_catalog.dart';
import '../services/audio_recording_service.dart';
import '../services/local_pronunciation_service.dart';
import '../widgets/model_comparison_cards.dart';
import 'focused_practice_screen.dart' show FocusedLetterDisplay;

class PronunciationCheckScreen extends ConsumerStatefulWidget {
  const PronunciationCheckScreen({this.service, this.audioService, super.key});
  final LocalPronunciationService? service;
  final AudioRecordingService? audioService;
  @override
  ConsumerState<PronunciationCheckScreen> createState() => _CheckState();
}

class _CheckState extends ConsumerState<PronunciationCheckScreen> {
  final _items = catalogPracticeItems(1).take(10).toList();
  late final _service = widget.service ?? LocalPronunciationService();
  late final _audio =
      widget.audioService ?? AudioRecordingService(enhanceSpeech: false);
  int _index = 0;
  bool _ready = false,
      _busy = false,
      _recording = false,
      _playing = false,
      _settingsNeeded = false;
  String? _error, _attemptId, _review;
  Uint8List? _recorded;
  Map<String, dynamic>? _result;
  Timer? _recordingLimit;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool clearError = true,
  }) async {
    setState(() {
      _busy = true;
      if (clearError) _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect() => _run(() async {
    final health = await _service.health();
    if (health['ready'] != true || health['item_count'] != 10) {
      throw StateError('The first ten letter checks are not ready.');
    }
    if (mounted) setState(() => _ready = true);
  });

  Future<void> _start() async {
    if (_busy || _recording || _playing || !_ready) return;
    await _run(() async {
      final permission = await _audio.requestPermission();
      if (!mounted) return;
      if (permission != MicrophonePermissionState.granted) {
        setState(
          () => _settingsNeeded =
              permission == MicrophonePermissionState.permanentlyDenied,
        );
        throw StateError('Allow microphone access to record your reading.');
      }
      await _audio.start();
      if (!mounted) {
        await _audio.stop();
        return;
      }
      setState(() {
        _recording = true;
        _recorded = null;
        _result = null;
        _review = null;
        _attemptId = const Uuid().v4();
        _settingsNeeded = false;
      });
      // Allow for stop latency below the server's 20-second limit.
      _recordingLimit = Timer(const Duration(seconds: 18), _stop);
    });
  }

  Future<void> _stop() async {
    if (!_recording || _busy) return;
    _recordingLimit?.cancel();
    setState(() => _recording = false);
    await _run(() async {
      final bytes = await _audio.stop();
      if (!mounted) return;
      _recorded = bytes;
      setState(() => _error = null);
      if (_recorded != null && _attemptId != null) await _submitRecording();
    }, clearError: false);
  }

  Future<void> _assess() async {
    if (_recorded == null || _attemptId == null) return;
    await _run(_submitRecording);
  }

  Future<void> _submitRecording() async {
    final result = await _service.assess(
      attemptId: _attemptId!,
      itemId: _items[_index].id,
      audio: _recorded!,
      compareZipformer: LocalPronunciationService.comparisonEnabled,
    );
    if (result['attempt_id'] != _attemptId ||
        result['item_id'] != _items[_index].id) {
      throw StateError(
        'The result does not match this recording. Retry the check.',
      );
    }
    if (mounted) setState(() => _result = result);
  }

  Future<void> _replay() async {
    setState(() {
      _playing = true;
      _error = null;
    });
    try {
      await _audio.replay(_recorded!);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not replay this recording.');
    } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _saveReview(String verdict) => _run(() async {
    await _service.review(_attemptId!, verdict);
    if (mounted) setState(() => _review = verdict);
  }, clearError: false);

  void _select(int value) {
    setState(() {
      _index = value;
      _result = null;
      _recorded = null;
      _attemptId = null;
      _review = null;
      _error = null;
    });
  }

  static String _message(Object error) => error is StateError
      ? error.message.toString()
      : 'The check could not finish. Please try again.';

  @override
  void dispose() {
    _recordingLimit?.cancel();
    unawaited(_audio.dispose());
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isDeveloperAccountProvider)) {
      return const Scaffold(
        body: Center(child: Text('Developer account required.')),
      );
    }
    final blocked = _busy || _recording || _playing;
    final result = _result;
    return PopScope(
      canPop: !blocked,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: BrandedPageTitle.toolbarHeight(context),
          title: const BrandedPageTitle('Takhti 1 pronunciation check'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'First 10 letter names',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            Text(
              _service.isHosted
                  ? 'Record a complete letter name, replay it, and review the model feedback. Audio is checked online. Review recordings and labels are temporary.'
                  : 'Record a complete letter name, replay it, and review the model feedback. Recordings and reviews stay on this computer.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var i = 0; i < _items.length; i++)
                  ChoiceChip(
                    label: Text('${i + 1}. ${_items[i].displayLabel}'),
                    selected: i == _index,
                    onSelected: blocked ? null : (_) => _select(i),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FocusedLetterDisplay(item: _items[_index], height: 220),
            const SizedBox(height: 12),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) ...[
              AppInlineError(
                message: _error!,
                onRetry: _busy
                    ? null
                    : !_ready
                    ? _connect
                    : _recorded != null
                    ? _assess
                    : null,
              ),
              if (_settingsNeeded)
                TextButton(
                  onPressed: _audio.openPermissionSettings,
                  child: const Text('Open microphone settings'),
                ),
            ],
            const SizedBox(height: 12),
            AppButton(
              label: _recording ? 'Stop and check' : 'Record letter name',
              key: const ValueKey('check-record'),
              iconData: _recording ? Icons.stop : Icons.mic,
              onPressed: _busy || _playing || !_ready
                  ? null
                  : _recording
                  ? _stop
                  : _start,
              fullWidth: true,
            ),
            if (_recorded != null) ...[
              TextButton.icon(
                onPressed: blocked ? null : _replay,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Hear my recording'),
              ),
              if (result == null)
                TextButton(
                  onPressed: blocked ? null : _assess,
                  child: const Text('Retry this recording'),
                ),
            ],
            if (result != null) ...[
              const SizedBox(height: 12),
              if (LocalPronunciationService.comparisonEnabled)
                ModelComparisonCards(
                  result: result,
                  showComparison: true,
                  checking: _busy,
                  onRetry: blocked ? null : _assess,
                )
              else
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch (result['verdict']) {
                          'match' => 'Sounds match',
                          'different' => 'Different sounds heard',
                          _ => 'Could not judge clearly',
                        },
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(result['feedback'] as String? ?? ''),
                      const SizedBox(height: 8),
                      const Text(
                        'This checks recognized sounds. It does not certify mastery or award stars.',
                      ),
                      Material(
                        color: Colors.transparent,
                        child: ExpansionTile(
                          title: const Text('See pronunciation evidence'),
                          children: [
                            ListTile(
                              title: const Text('Expected sounds'),
                              subtitle: Text(
                                '${result['expected_phonemes']}',
                                textDirection: TextDirection.rtl,
                                style: const TextStyle(
                                  fontFamily: 'NotoNaskhArabic',
                                  fontSize: 24,
                                ),
                              ),
                            ),
                            ListTile(
                              title: const Text('Recognized sounds'),
                              subtitle: Text(
                                '${result['observed_phonemes']}',
                                textDirection: TextDirection.rtl,
                                style: const TextStyle(
                                  fontFamily: 'NotoNaskhArabic',
                                  fontSize: 24,
                                ),
                              ),
                            ),
                            ListTile(
                              title: const Text('Timing'),
                              subtitle: Text('${result['timing_status']}'),
                            ),
                            ListTile(
                              title: const Text('Model'),
                              subtitle: Text(
                                '${result['model']}\n${result['inference_seconds']} seconds',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              const Text(
                'Your review: was the recorded pronunciation correct?',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final value in ['correct', 'incorrect', 'unsure'])
                    ChoiceChip(
                      label: Text(switch (value) {
                        'correct' => 'Correct',
                        'incorrect' => 'Incorrect',
                        _ => 'Unsure',
                      }),
                      selected: _review == value,
                      onSelected: blocked ? null : (_) => _saveReview(value),
                    ),
                ],
              ),
              if (_review != null)
                const Text('Review saved with this recording.'),
            ],
            const SizedBox(height: 12),
            if (_index < 9)
              AppButton(
                label: 'Next letter',
                onPressed: blocked ? null : () => _select(_index + 1),
                variant: AppButtonVariant.outlined,
                fullWidth: true,
              ),
          ],
        ),
      ),
    );
  }
}
