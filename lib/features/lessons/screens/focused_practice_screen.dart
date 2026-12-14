import '../widgets/practice_feedback_card.dart';
import '../services/lesson_voice_controller.dart';
import '../widgets/lesson_voice_scope.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import '../data/practice_catalog.dart';
import 'lesson_content_screen.dart' show ConnectedQaidaArabic;
import '../../family/models/learner_rewards_summary.dart';
import '../../family/view_models/family_view_models.dart';
import '../widgets/practice_success_celebration_dialog.dart';
import 'package:uuid/uuid.dart';
import '../services/lesson_assessment_service.dart';
import '../services/published_catalog_service.dart';
import '../services/local_pronunciation_service.dart';
import '../widgets/model_comparison_cards.dart';
import '../widgets/hold_to_skip_button.dart';
import '../widgets/voice_lantern.dart';
import '../widgets/takhti_journey_marker.dart';
import '../../auth/view_models/auth_view_models.dart';
import '../widgets/makharij_guidance.dart';
import '../widgets/practice_mascot_feedback.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/index.dart';
import '../../../shared/widgets/navigation/parent_access_button.dart';
import '../../../app/app_navigation.dart';
import '../models/focused_practice_launch.dart';
import '../models/lesson_session.dart';
import '../models/pronunciation_result.dart';
import '../models/qaida_lesson_item.dart';
import '../models/qaida_curriculum.dart';
import '../services/audio_recording_service.dart';
import '../view_models/lesson_view_models.dart';

enum FocusedPracticeStatus {
  permissionRequired,
  permissionPermanentlyDenied,
  ready,
  recording,
  recorded,
  assessing,
  passed,
  retry,
  uncertain,
  retryLimitReached,
  demoFeedback,
  modelReviewed,
}

class FocusedPracticeScreen extends ConsumerStatefulWidget {
  const FocusedPracticeScreen({
    required this.launch,
    this.audioService,
    this.modelService,
    this.voiceController,
    super.key,
  });

  final FocusedPracticeLaunch launch;
  final AudioRecordingService? audioService;
  final LocalPronunciationService? modelService;
  final LessonVoiceController? voiceController;

  @override
  ConsumerState<FocusedPracticeScreen> createState() =>
      _FocusedPracticeScreenState();
}

class _FocusedPracticeScreenState extends ConsumerState<FocusedPracticeScreen>
    with WidgetsBindingObserver {
  late FocusedPracticeLaunch _launch;
  Timer? _recordingTimer;
  int _recordingSeconds = 0;
  late final AudioRecordingService _audioService;
  late final LessonVoiceController _voice;
  final ScrollController _scroll = ScrollController();
  Object? _lastFeedback;
  LocalPronunciationService? _modelService;
  Uint8List? _recordingBytes;
  Uint8List? _referenceAudioBytes;
  int _playbackRequest = 0;
  PronunciationResult? _result;
  int? _attemptsToPass;
  Map<String, dynamic>? _modelResult;
  String? _modelError;
  bool _modelChecking = false;
  LearnerRewardsSummary? _rewards;
  bool _recoveredResult = false;
  String? _errorMessage;
  String? _attemptId;
  String? _modelAttemptId;
  bool _recovering = false;
  bool _reviewRefreshUnavailable = false;
  bool _listening = false;
  bool _recording = false;
  bool _recordingPressActive = false;
  bool _recordingPressCancelled = false;
  bool _stoppingRecording = false;
  bool _leaving = false;
  bool _submitting = false;
  bool _replaying = false;
  bool _requestingPermission = false;
  bool _permissionGranted = false;
  bool _permissionPermanentlyDenied = false;
  late PracticeVisitAttempts _visitAttempts;
  PracticeMascotFeedback _mascotFeedback = PracticeMascotFeedback();
  final GlobalKey _mascotKey = GlobalKey();
  bool _assessmentUnavailable = false;
  bool _savingProgress = false;
  bool get _skippedRetry => _launch.purpose == PracticePurpose.skippedRetry;
  bool get _canSkip =>
      !_reviewMode &&
      !_launch.isRevision &&
      !_skippedRetry &&
      _launch.voiceSessionId != null &&
      (_launch.selectedItem.status == QaidaPracticeItemStatus.current ||
          _launch.selectedItem.status == QaidaPracticeItemStatus.skipped) &&
      _result?.eligibleForMastery != true;

  QariMascotMood get _mascotMood {
    if (_recording || _listening || _replaying) return QariMascotMood.listening;
    if (_stoppingRecording || _submitting || (_reviewMode && _modelChecking)) {
      return QariMascotMood.thinking;
    }
    if (_reviewMode || _result == null || _assessmentUnavailable) {
      return QariMascotMood.idle;
    }
    if (_recoveredResult) {
      return _result!.eligibleForMastery
          ? QariMascotMood.happy
          : QariMascotMood.idle;
    }
    return _mascotFeedback.mood;
  }

  bool get _hasNextWord =>
      !_reviewMode &&
      !_launch.isRevision &&
      !_skippedRetry &&
      _launch.voiceSessionId != null &&
      _launch.practiceItems.any(
        (item) => item.status == QaidaPracticeItemStatus.scheduledNext,
      );

  bool get _hasUsableRecording => _recordingBytes?.isNotEmpty == true;
  PublishedCatalog? get _catalog =>
      PublishedCatalogService.forPlan(_launch.lessonLaunch.studyPlanItemId);
  Map<String, dynamic>? get _publishedItem =>
      _catalog?.items[_launch.selectedItem.id];
  QaidaPracticeItem get _practiceItem => _launch.selectedItem.copyWith(
    referenceOverride: _publishedItem?['reference_text'] as String?,
  );
  Map<String, dynamic>? get _teacherAsset =>
      _publishedItem?['teacher_audio'] as Map<String, dynamic>?;
  bool get _hasReferenceAudio =>
      _teacherAsset != null || _referenceAudioAsset != null;
  String? get _referenceAudioAsset {
    final item = _launch.selectedItem;
    if (_practiceItem.spokenReference != item.spokenReference) return null;
    return _launch.qariGuide.referenceAudioAsset(
      item.takhtiNumber,
      item.lessonId,
    );
  }

  bool get _reviewMode => _launch.purpose == PracticePurpose.modelReview;
  bool get _limitReached => !_reviewMode && _visitAttempts.limitReached;
  bool get _reviewCanFinish =>
      _reviewMode &&
      (_modelService == null ? _hasUsableRecording : _modelResult != null);
  bool get _busy =>
      _leaving ||
      _requestingPermission ||
      _stoppingRecording ||
      _listening ||
      _replaying ||
      _submitting ||
      _savingProgress;

  FocusedPracticeStatus get _status {
    if (_stoppingRecording || _submitting) {
      return FocusedPracticeStatus.assessing;
    }
    if (_recording) return FocusedPracticeStatus.recording;
    if (_reviewMode && _modelResult != null) {
      return FocusedPracticeStatus.modelReviewed;
    }
    if (_result?.isDemo == true) return FocusedPracticeStatus.demoFeedback;
    if (_result?.eligibleForMastery == true) {
      return FocusedPracticeStatus.passed;
    }
    if (_result?.isUncertain == true) return FocusedPracticeStatus.uncertain;
    if (_limitReached) return FocusedPracticeStatus.retryLimitReached;
    if (_result != null) return FocusedPracticeStatus.retry;
    if (_hasUsableRecording) return FocusedPracticeStatus.recorded;
    if (_permissionPermanentlyDenied) {
      return FocusedPracticeStatus.permissionPermanentlyDenied;
    }
    if (!_permissionGranted) return FocusedPracticeStatus.permissionRequired;
    return FocusedPracticeStatus.ready;
  }

  @override
  void initState() {
    super.initState();
    _launch = widget.launch;
    WidgetsBinding.instance.addObserver(this);
    _audioService = widget.audioService ?? AudioRecordingService();
    _voice = widget.voiceController ?? LessonVoiceController();
    if (_reviewMode && _launch.selectedItem.takhtiNumber <= maxCatalogTakhti) {
      _modelService = widget.modelService ?? LocalPronunciationService();
    }
    _visitAttempts = PracticeVisitAttempts(maxAttempts: _launch.maxAttempts);
    _refreshPermission();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted && !_reviewMode && !_launch.isRevision && !_skippedRetry) {
        await _recoverAssessment(automatic: true);
        if (mounted &&
            _result == null &&
            !_recordingPressActive &&
            !_recording &&
            !MediaQuery.accessibleNavigationOf(context)) {
          unawaited(
            _voice.playEvent(
              LessonVoiceEvent.instruction,
              onceKey:
                  'instruction/${_launch.lessonLaunch.childId}/${_launch.voiceSessionId ?? _launch.lessonLaunch.studyPlanItemId}',
            ),
          );
        }
      }
    });
  }

  Future<void> _recoverAssessment({bool automatic = false}) async {
    if (_reviewMode ||
        _launch.isRevision ||
        _skippedRetry ||
        _busy ||
        _recording) {
      return;
    }
    setState(() {
      _submitting = true;
      _recovering = true;
      _errorMessage = null;
    });
    try {
      final result = await ref
          .read(lessonAssessmentServiceProvider)
          .recoverLatest(
            childId: _launch.lessonLaunch.childId,
            studyPlanItemId: _launch.lessonLaunch.studyPlanItemId,
            practiceItemId: _launch.selectedItem.id,
            expectedReference: _practiceItem.spokenReference,
            retryIncomplete: !automatic,
          );
      if (!mounted) return;
      setState(() {
        _recovering = false;
        _reviewRefreshUnavailable = false;
        if (result != null) {
          // Recovered attempts do not consume this visit's allowance.
          _result = result;
          _attemptsToPass = null;
          if (result.isModel) _modelResult = result.modelDetails;
          _recoveredResult = true;
        }
      });
      if (result != null) {
        unawaited(_loadAttemptsToPass(result));
        await _refreshRewards();
      }
    } catch (error) {
      if (mounted) {
        if (automatic) {
          // A missing historical result can be retried later.
          setState(() {
            _recovering = false;
            _reviewRefreshUnavailable = true;
          });
          debugPrint(
            'Saved assessment lookup unavailable (${error.runtimeType}).',
          );
        } else {
          setState(() => _errorMessage = _friendlyAssessmentError(error));
        }
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _refreshPermission() async {
    final permission = await _audioService.permissionState;
    if (!mounted) return;
    setState(() {
      _permissionGranted = permission == MicrophonePermissionState.granted;
      _permissionPermanentlyDenied =
          permission == MicrophonePermissionState.permanentlyDenied;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordingTimer?.cancel();
    _recordingPressActive = false;
    _recordingPressCancelled = true;
    if (widget.voiceController == null) _voice.dispose();
    _scroll.dispose();
    unawaited(_audioService.dispose());
    _modelService?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_busy && !_recording && !_recordingPressActive) {
        unawaited(_recoverAssessment(automatic: true));
      }
      return;
    }
    _playbackRequest++;
    if (_recordingPressActive || _listening || _replaying) {
      setState(() {
        _recordingPressActive = false;
        _listening = false;
        _replaying = false;
      });
    }
    _recordingPressCancelled = true;
    _recordingTimer?.cancel();
    if (_recording) unawaited(_finishRecording(submit: false));
    unawaited(_audioService.stopPlayback());
  }

  void _startRecordingPress() {
    if (_recordingPressActive || _recording || _busy || _limitReached) return;
    setState(() {
      _recordingPressActive = true;
      _recordingPressCancelled = false;
    });
    unawaited(_beginHoldRecording());
  }

  void _endRecordingPress() {
    if (!_recordingPressActive) return;
    setState(() {
      _recordingPressActive = false;
      _recordingPressCancelled = false;
    });
    if (_recording) unawaited(_finishRecording(submit: true));
  }

  void _cancelRecordingPress() {
    if (!_recordingPressActive) return;
    _recordingPressActive = false;
    _recordingPressCancelled = true;

    // Defer pointer cancellation until the widget tree unlocks.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _recordingPressActive) return;
      if (_recording) {
        unawaited(_finishRecording(submit: false));
      } else if (_requestingPermission) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _toggleRecordingForAccessibility() {
    if (_recording || _recordingPressActive) {
      _endRecordingPress();
    } else {
      _startRecordingPress();
    }
  }

  Future<void> _beginHoldRecording() async {
    if (_recording || _busy || _limitReached) return;
    setState(() => _requestingPermission = true);
    try {
      final permission = await _audioService.requestPermission();
      if (permission != MicrophonePermissionState.granted) {
        if (!mounted) {
          return;
        }
        setState(() {
          _recordingPressActive = false;
          _permissionGranted = false;
          _permissionPermanentlyDenied =
              permission == MicrophonePermissionState.permanentlyDenied;
          _errorMessage = _permissionPermanentlyDenied
              ? 'Microphone access is blocked. Enable it in Android settings.'
              : 'Microphone permission is required to record practice.';
        });
        return;
      }

      if (!mounted) return;
      if (!_recordingPressActive) {
        setState(() {
          _permissionGranted = true;
          _permissionPermanentlyDenied = false;
          _errorMessage = null;
        });
        return;
      }

      await _voice.stopBeforeAudio();
      if (!mounted || !_recordingPressActive) return;
      await _audioService.start();
      if (!mounted) {
        await _audioService.stop();
        return;
      }
      setState(() {
        _permissionGranted = true;
        _permissionPermanentlyDenied = false;
        _recording = true;
        _recordingSeconds = 0;
        _assessmentUnavailable = false;
        _recordingBytes = null;
        _attemptId = null;
        _modelAttemptId = null;
        _result = null;
        _modelResult = null;
        _modelError = null;
        _modelChecking = false;
        _errorMessage = null;
      });
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || !_recording) {
          timer.cancel();
          return;
        }
        setState(() => _recordingSeconds = timer.tick);
        if (timer.tick >= AudioRecordingService.recordingLimit.inSeconds) {
          timer.cancel();
          _recordingPressActive = false;
          unawaited(_finishRecording(submit: true));
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _recordingPressActive = false;
        _errorMessage = 'Could not start recording.';
      });
    } finally {
      if (mounted) {
        setState(() => _requestingPermission = false);
        if (_recording && !_recordingPressActive) {
          unawaited(_finishRecording(submit: !_recordingPressCancelled));
        }
      }
    }
  }

  Future<void> _finishRecording({required bool submit}) async {
    if (!_recording || _stoppingRecording || _submitting) return;
    _recordingTimer?.cancel();
    setState(() {
      _recording = false;
      _stoppingRecording = true;
    });
    try {
      final bytes = await _audioService.stop();
      _attemptId = const Uuid().v4();
      _recovering = false;
      if (!mounted) return;
      setState(() {
        _stoppingRecording = false;
        _recordingBytes = submit ? bytes : null;
        _result = null;
        _errorMessage = submit
            ? bytes.isEmpty
                  ? 'No voice was recorded. Try again.'
                  : null
            : 'Recording cancelled. Hold to try again.';
      });
      if (submit && bytes.isNotEmpty && _modelService != null) {
        unawaited(_checkWithModel(bytes, _attemptId!));
      }
      if (submit && bytes.isNotEmpty && !_reviewMode) {
        await _submitForFeedback();
      }
    } catch (error) {
      debugPrint('Focused practice recording stop failed: $error');
      if (!mounted) return;
      setState(() {
        _stoppingRecording = false;
        _recordingBytes = null;
        _errorMessage = 'Could not finish recording. Please try again.';
      });
    }
  }

  Future<Uint8List> _loadReferenceAudio() async {
    final asset = _teacherAsset;
    if (asset != null) return PublishedCatalogService().teacherAudio(asset);
    final data = await rootBundle.load(_referenceAudioAsset!);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<void> _playAudio({required bool reference}) async {
    if (_busy || _recording || (reference && !_hasReferenceAudio)) return;
    if (!reference && !_hasUsableRecording) {
      setState(() => _errorMessage = 'Record your voice first.');
      return;
    }

    final request = ++_playbackRequest;
    bool current() => mounted && request == _playbackRequest;
    setState(() {
      _listening = reference;
      _replaying = !reference;
      _errorMessage = null;
    });
    try {
      final bytes = reference
          ? _referenceAudioBytes ?? await _loadReferenceAudio()
          : _recordingBytes!;
      if (!current()) return;
      if (reference) _referenceAudioBytes = bytes;
      await _voice.stopBeforeAudio();
      if (!current()) return;
      await _audioService.replay(bytes);
    } catch (_) {
      if (current()) {
        setState(
          () => _errorMessage = reference
              ? 'Could not play the example. Try again.'
              : 'Could not replay this recording.',
        );
      }
    } finally {
      if (current()) {
        setState(() {
          _listening = false;
          _replaying = false;
        });
      }
    }
  }

  Future<void> _submitForFeedback() async {
    if (_busy || _recording || _limitReached) return;
    final bytes = _recordingBytes;
    if (bytes == null || bytes.isEmpty) {
      setState(() => _errorMessage = 'Record your voice first.');
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
      _assessmentUnavailable = false;
    });
    var assessmentReturned = false;
    try {
      final item = _practiceItem;
      final lessonItem = QaidaLessonItem(
        id: item.lessonId,
        takhtiNumber: item.takhtiNumber,
        itemOrder: item.orderIndex + 1,
        itemType: QaidaLessonItemType.letters,
        arabicText: item.spokenReference,
        transliteration: item.transliteration,
        instruction: 'Focused practice item',
        isActive: true,
      );
      final result = await ref
          .read(lessonAssessmentServiceProvider)
          .submitRecording(
            childId: _launch.lessonLaunch.childId,
            studyPlanItemId: _launch.lessonLaunch.studyPlanItemId,
            lessonItem: lessonItem,
            audioBytes: bytes,
            attemptId: _attemptId,
            practiceItemId: item.id,
            purpose: _launch.isRevision ? 'revision' : 'lesson',
          );
      assessmentReturned = true;
      if (!mounted) {
        return;
      }
      setState(() {
        _visitAttempts.recordAssessment(
          passed: result.eligibleForMastery,
          resultId: result.id,
          countsTowardLimit: result.countsTowardAttemptLimit,
        );
        _result = result;
        _attemptsToPass = null;
        _mascotFeedback.record(result);
        if (result.isModel) _modelResult = result.modelDetails;
        _recoveredResult = false;
        if (result.isDemo) {
          _errorMessage =
              'This is demo feedback only. You can return to the lesson or record again.';
          _recordingBytes = null;
        } else if (result.eligibleForMastery) {
          _errorMessage = null;
        } else if (_visitAttempts.limitReached) {
          _recordingBytes = null;
          _errorMessage = null;
        } else {
          _recordingBytes = null;
          _errorMessage = null;
        }
      });
      unawaited(_loadAttemptsToPass(result));
      if (!_reviewMode) {
        unawaited(
          _voice.playEvent(
            voiceForResult(
              result,
              canRetry: !_limitReached,
              consecutiveMisses: _mascotFeedback.consecutiveMisses,
            ),
            onceKey: 'result/${result.id}',
          ),
        );
      }
      await _refreshRewards();
      if (!mounted) return;
      if (ref.exists(familyDashboardProvider)) {
        unawaited(
          ref
              .read(familyDashboardProvider.notifier)
              .refreshLearnerSummary(_launch.lessonLaunch.childId)
              .catchError((Object error) {
                debugPrint(
                  'Learner summary refresh unavailable (${error.runtimeType}).',
                );
              }),
        );
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = _friendlyAssessmentError(error);
        _assessmentUnavailable = !assessmentReturned;
        if (error is AssessmentSubmissionException &&
            error.code == 'unusable_speech') {
          _recordingBytes = null;
          _attemptId = null;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _loadAttemptsToPass(PronunciationResult result) async {
    if (!result.eligibleForMastery) return;
    try {
      final count = await ref
          .read(lessonAssessmentServiceProvider)
          .attemptsToPass(
            result: result,
            studyPlanItemId: _launch.lessonLaunch.studyPlanItemId,
            practiceItemId: _launch.selectedItem.id,
            expectedReference: _practiceItem.spokenReference,
            purpose: _launch.isRevision ? 'revision' : 'lesson',
          );
      if (mounted && identical(_result, result)) {
        setState(() => _attemptsToPass = count);
      }
    } catch (_) {
      // The saved score is usable without the history count.
    }
  }

  Future<void> _checkWithModel(Uint8List bytes, String attemptId) async {
    final service = _modelService;
    if (service == null || !mounted) return;
    setState(() {
      _modelAttemptId = attemptId;
      _modelChecking = true;
      _modelError = null;
    });
    try {
      final item = _practiceItem;
      final result = await service.assess(
        attemptId: attemptId,
        itemId: item.id,
        audio: bytes,
        compareZipformer: _reviewMode && ref.read(isDeveloperAccountProvider),
      );
      if (result['attempt_id'] != attemptId || result['item_id'] != item.id) {
        throw StateError('The model response does not match this recording.');
      }
      if (mounted && _modelAttemptId == attemptId) {
        setState(() => _modelResult = result);
      }
    } catch (_) {
      if (mounted && _modelAttemptId == attemptId) {
        setState(
          () => _modelError =
              'Model check is unavailable. Check your connection and try a new recording.',
        );
      }
    } finally {
      if (mounted && _modelAttemptId == attemptId) {
        setState(() => _modelChecking = false);
      }
    }
  }

  Future<void> _refreshRewards() async {
    final summary = await ref
        .read(lessonAssessmentServiceProvider)
        .fetchRewards(_launch.lessonLaunch.childId);
    if (mounted) setState(() => _rewards = summary);
  }

  String _friendlyAssessmentError(Object error) {
    if (error is AssessmentSubmissionException) {
      if (_modelService != null &&
          error.message.startsWith('Assessment interrupted')) {
        return 'Online lesson assessment is unavailable. You can still review the model check below; progress was not saved.';
      }
      return error.message;
    }
    debugPrint('Focused practice assessment failed: $error');
    return 'We could not submit this recording. Check your connection and try again.';
  }

  Future<void> _openMicrophoneSettings() async {
    await _audioService.openPermissionSettings();
    if (mounted) await _refreshPermission();
  }

  Future<void> _skipWord() async {
    if (!_canSkip || _busy || _recording || _recordingPressActive) return;
    setState(() {
      _savingProgress = true;
      _errorMessage = null;
    });
    try {
      await _voice.stopBeforeAudio();
      await _audioService.stopPlayback();
      final saved = await ref
          .read(lessonSessionServiceProvider)
          .skipItem(
            sessionId: _launch.voiceSessionId!,
            itemId: _launch.selectedItem.id,
          );
      if (!mounted) return;
      Navigator.of(context).pop<FocusedPracticeOutcome>(
        FocusedPracticeOutcome(completed: false, skipped: true, session: saved),
      );
    } catch (_) {
      if (mounted) {
        const message =
            'Could not skip this word. Check your connection and try again.';
        setState(() => _errorMessage = message);
        showAppMessage(context, message);
      }
    } finally {
      if (mounted) setState(() => _savingProgress = false);
    }
  }

  Future<void> _completePractice() async {
    if (_busy) return;
    if (_reviewMode) {
      Navigator.of(context).pop<FocusedPracticeOutcome>(
        const FocusedPracticeOutcome(completed: false),
      );
      return;
    }
    if (_result == null ||
        (!_launch.isRevision && _result?.eligibleForMastery != true)) {
      setState(
        () => _errorMessage =
            'Nice try, ${_launch.childName}. Let’s repeat it slowly.',
      );
      return;
    }
    LessonSession? saved;
    final normalLesson = !_launch.isRevision && !_reviewMode && !_skippedRetry;
    if (_skippedRetry || (normalLesson && _launch.voiceSessionId != null)) {
      setState(() {
        _savingProgress = true;
        _errorMessage = null;
      });
      try {
        await _voice.stopBeforeAudio();
        await _audioService.stopPlayback();
        saved = await ref
            .read(lessonSessionServiceProvider)
            .completeItem(
              sessionId: _launch.voiceSessionId!,
              itemId: _launch.selectedItem.id,
              result: _result!,
            );
        if (!mounted) return;
        ref.invalidate(lessonPreparationProvider(_launch.lessonLaunch));
        if (ref.exists(familyDashboardProvider)) {
          unawaited(
            ref
                .read(familyDashboardProvider.notifier)
                .refreshLearnerSummary(_launch.lessonLaunch.childId)
                .catchError((Object error) {
                  debugPrint('Progress refresh unavailable: $error');
                }),
          );
        }
        final next = normalLesson ? _launch.nextInSession(saved) : null;
        if (next != null) {
          setState(() {
            _launch = next;
            _result = null;
            _attemptsToPass = null;
            _recordingBytes = null;
            _referenceAudioBytes = null;
            _attemptId = null;
            _modelResult = null;
            _modelError = null;
            _modelAttemptId = null;
            _lastFeedback = null;
            _recoveredResult = false;
            _assessmentUnavailable = false;
            _reviewRefreshUnavailable = false;
            _recordingSeconds = 0;
            _visitAttempts = PracticeVisitAttempts(
              maxAttempts: next.maxAttempts,
            );
            _mascotFeedback = PracticeMascotFeedback();
          });
          if (_scroll.hasClients) _scroll.jumpTo(0);
          if (!MediaQuery.disableAnimationsOf(context)) {
            await Future<void>.delayed(const Duration(milliseconds: 300));
          }
          return;
        }
      } catch (_) {
        if (mounted) {
          const message =
              'Could not save lesson progress. Check your connection and try again.';
          setState(() => _errorMessage = message);
          showAppMessage(context, message);
        }
        return;
      } finally {
        if (mounted) setState(() => _savingProgress = false);
      }
    }
    if (!mounted) return;
    Navigator.of(context).pop<FocusedPracticeOutcome>(
      FocusedPracticeOutcome(
        completed: !_launch.isRevision,
        result: _result,
        session: saved,
      ),
    );
  }

  Future<void> _stopAudioAndLeave() async {
    if (_leaving ||
        _submitting ||
        _stoppingRecording ||
        _requestingPermission ||
        _savingProgress) {
      return;
    }
    setState(() {
      _leaving = true;
      _recordingPressActive = false;
      _recordingPressCancelled = true;
    });
    _playbackRequest++;
    try {
      if (_recording) {
        await _finishRecording(submit: false);
      }
      await _voice.stopBeforeAudio();
      await _audioService.stopPlayback();
    } catch (error) {
      debugPrint('Focused practice audio cleanup failed: $error');
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => LessonVoiceHost(
    controller: _voice,
    replayEnabled: !_busy && !_recording && !_recordingPressActive,
    child: _buildPractice(context),
  );

  Widget _buildPractice(BuildContext context) {
    final feedback = _result ?? _modelResult ?? _errorMessage;
    if (feedback != null && feedback != _lastFeedback) {
      _lastFeedback = feedback;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          if (MediaQuery.disableAnimationsOf(context)) {
            _scroll.jumpTo(0);
          } else {
            _scroll.animateTo(
              0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
            );
          }
        }
      });
    }
    final item = _practiceItem;
    final heardPhonemes = _modelResult?['observed_phonemes'] as String? ?? '';
    final targetPhonemes = _modelResult?['expected_phonemes'] as String? ?? '';
    final canFinish =
        (_reviewCanFinish ||
            _result?.eligibleForMastery == true ||
            (_launch.isRevision && _result != null)) &&
        !_busy;

    return PopScope(
      canPop: !_recording && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stopAudioAndLeave();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final focusHeight = (constraints.maxHeight * 0.34)
              .clamp(240.0, 320.0)
              .toDouble();
          return AppScreenScaffold(
            title: _reviewMode
                ? 'Review ${item.displayLabel}'
                : _skippedRetry
                ? 'Retry ${item.displayLabel}'
                : _launch.isRevision
                ? 'Revise ${item.displayLabel}'
                : 'Practise ${item.displayLabel.replaceFirstMapped(RegExp(r'^[a-z]'), (match) => match[0]!.toUpperCase())}',
            showHeader: false,
            maxContentWidth: 760,
            scrollable: true,
            scrollController: _scroll,
            actions: _busy || _recording
                ? null
                : [
                    if (_canSkip) ...[
                      HoldToSkipButton(onSkip: _skipWord),
                      const SizedBox(width: 8),
                    ],
                    ParentAccessButton(
                      outlined: false,
                      onAuthorized: () {
                        ref
                            .read(appDestinationProvider.notifier)
                            .select(AppMainDestination.home);
                        Navigator.of(
                          context,
                        ).popUntil((route) => route.isFirst);
                      },
                    ),
                  ],
            footer: !canFinish
                ? AppButton(
                    label: 'Back to lesson',
                    onPressed: _busy || _recording
                        ? null
                        : () => Navigator.pop(context),
                    variant: AppButtonVariant.outlined,
                    fullWidth: true,
                  )
                : LayoutBuilder(
                    builder: (context, bounds) => AppButtonGroup(
                      axis: AppButtonGroup.forWidth(context, bounds.maxWidth),
                      children: [
                        AppButton(
                          label: 'Back',
                          onPressed: _busy || _recording
                              ? null
                              : () => Navigator.pop(context),
                          iconData: Icons.chevron_left_rounded,
                          variant: AppButtonVariant.outlined,
                        ),
                        AppButton(
                          label: _launch.isRevision
                              ? 'Finish revision'
                              : _hasNextWord
                              ? 'Next'
                              : 'Done',
                          onPressed: _completePractice,
                          iconData: Icons.check_circle_outline_rounded,
                          variant: AppButtonVariant.filled,
                        ),
                      ],
                    ),
                  ),
            children: [
              Row(
                children: [
                  TakhtiJourneyMarker(
                    childId: _launch.lessonLaunch.childId,
                    number: item.takhtiNumber,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Takhti ${item.takhtiNumber}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        StepProgressBar(
                          key: ValueKey(item.takhtiNumber),
                          value:
                              (_launch.selectedIndex + 1) /
                              _launch.practiceItems.length,
                          semanticsLabel:
                              'Word ${_launch.selectedIndex + 1} of ${_launch.practiceItems.length}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 84),
                    child: Text(
                      _launch.isRevision
                          ? 'Practice word'
                          : '${_launch.selectedIndex + 1} / ${_launch.practiceItems.length}',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _PracticeStatusBar(
                status: _status,
                showListen: _hasReferenceAudio,
                reviewMode: _reviewMode,
                attempts: _visitAttempts.assessedAttempts,
                maxAttempts: _launch.maxAttempts,
                mood: _mascotMood,
                showMascot: true,
                mascotKey: _mascotKey,
                animateMascot: true,
                repeatedMisses: _mascotFeedback.consecutiveMisses >= 3,
                onOpenSettings: _permissionPermanentlyDenied
                    ? _openMicrophoneSettings
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_reviewRefreshUnavailable)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Could not refresh saved progress. Reconnect and reopen this lesson to check for updates.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              if (_catalog?.cached == true)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Showing a saved lesson. Reconnect to refresh reviewed results.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              PracticeCardSwitcher(
                wordId: item.id,
                child: PracticeFeedbackCard(
                  key: ValueKey(item.id),
                  height: focusHeight,
                  recordingHeld: _recordingPressActive,
                  word: FocusedLetterDisplay(item: item, height: focusHeight),
                  resultId: _result?.id,
                  celebrate:
                      _result?.eligibleForMastery == true && !_recoveredResult,
                  enabled: !_busy && !_recording,
                  result: _result != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_result!.isModel)
                              ModelComparisonCards.saved(
                                assessment: _result!,
                                attemptsToPass: _attemptsToPass,
                                showComparison: ref.watch(
                                  isDeveloperAccountProvider,
                                ),
                                embedded: true,
                              )
                            else
                              FeedbackPanel(result: _result!),
                            if (_result!.isModel)
                              MakharijGuidance(result: _result!),
                          ],
                        )
                      : null,
                ),
              ),
              if ((_publishedItem?['description'] as String?)?.isNotEmpty ==
                  true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_publishedItem!['description'] as String),
                ),
              if ((_publishedItem?['makharij_hint'] as String?)?.isNotEmpty ==
                  true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_publishedItem!['makharij_hint'] as String),
                ),
              const SizedBox(height: AppSpacing.md),
              PracticeActionPanel(
                inputLevel: _audioService.inputLevel,
                recordingSeconds: _recordingSeconds,
                showListen: _hasReferenceAudio,
                held: _recordingPressActive,
                recording: _recording,
                assessing: _stoppingRecording || _submitting,
                hasRecording: _hasUsableRecording,
                onListen: !_hasReferenceAudio || _busy || _recording
                    ? null
                    : () => _playAudio(reference: true),
                onHoldStart:
                    (_busy ||
                            _limitReached ||
                            _result?.eligibleForMastery == true ||
                            _permissionPermanentlyDenied) &&
                        !_recording
                    ? null
                    : _startRecordingPress,
                onHoldEnd: _endRecordingPress,
                onHoldCancel: _cancelRecordingPress,
                onAccessibleTap:
                    !_recordingPressActive &&
                        (_busy ||
                            _limitReached ||
                            _result?.eligibleForMastery == true ||
                            _permissionPermanentlyDenied)
                    ? null
                    : _toggleRecordingForAccessibility,
                onReplay: _busy || _recording || !_hasUsableRecording
                    ? null
                    : () => _playAudio(reference: false),
              ),
              const SizedBox(height: 12),
              if (_reviewMode && _modelService == null) ...[
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'Model checking is not enabled in this build. Review recordings do not save lesson progress.',
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppInlineError(
                  message: _errorMessage!,
                  onRetry: _recovering && !_busy
                      ? _recoverAssessment
                      : _hasUsableRecording &&
                            _result == null &&
                            !_limitReached &&
                            !_busy
                      ? _submitForFeedback
                      : null,
                  retryLabel: _recovering ? 'Check result' : 'Send again',
                ),
              ],
              if (_result != null) ...[
                const SizedBox(height: AppSpacing.md),
                if (_result!.newReward != null && !_recoveredResult)
                  EarnedStarsNotice(
                    key: ValueKey(_result!.newReward!.id),
                    grant: _result!.newReward!,
                    animate: true,
                  )
                else if (_rewards?.todayEffortEarned == true)
                  const Text('Today’s effort star: earned'),
                if (_result!.isDemo)
                  TextButton(
                    onPressed: _stopAudioAndLeave,
                    child: const Text('Return to lesson (demo only)'),
                  ),
              ],
              if (_modelService != null &&
                  (_modelChecking ||
                      _modelResult != null ||
                      _modelError != null)) ...[
                const SizedBox(height: AppSpacing.md),
                if (_reviewMode && _modelResult != null)
                  ModelComparisonCards(
                    result: _modelResult!,
                    showComparison: ref.watch(isDeveloperAccountProvider),
                    checking: _modelChecking,
                    onRetry:
                        _recordingBytes == null ||
                            _modelAttemptId == null ||
                            _busy
                        ? null
                        : () => _checkWithModel(
                            _recordingBytes!,
                            _modelAttemptId!,
                          ),
                  )
                else
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Local model comparison',
                          style: AppTextStyles.titleMedium(context),
                        ),
                        if (_modelChecking)
                          const Text('Checking the recognized sounds...'),
                        if (_modelResult != null) ...[
                          Text(switch (_modelResult!['verdict']) {
                            'match' =>
                              'Recognized sounds match the reading target.',
                            'different' =>
                              'Recognized sounds differ from the reading target.',
                            _ => 'The model is uncertain about this reading.',
                          }),
                          Text(_modelResult!['feedback']?.toString() ?? ''),
                          const SizedBox(height: AppSpacing.sm),
                          const Text('Model heard (phonetic text)'),
                          SelectableText(
                            heardPhonemes.trim().isEmpty
                                ? 'No clear sounds recognized'
                                : heardPhonemes,
                            key: const ValueKey('model-heard-phonemes'),
                            textDirection: heardPhonemes.trim().isEmpty
                                ? Directionality.of(context)
                                : TextDirection.rtl,
                            style: heardPhonemes.trim().isEmpty
                                ? AppTextStyles.bodyMedium(context)
                                : const TextStyle(
                                    fontFamily: 'NotoNaskhArabic',
                                    fontSize: 26,
                                  ),
                          ),
                          if (targetPhonemes.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.sm),
                            const Text('Target sounds'),
                            SelectableText(
                              targetPhonemes,
                              key: const ValueKey('model-target-phonemes'),
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(
                                fontFamily: 'NotoNaskhArabic',
                                fontSize: 26,
                              ),
                            ),
                          ],
                          const Text(
                            'These are the model’s estimated sounds, not a word-for-word transcript.',
                          ),
                          const Text(
                            'Review signal only. It does not certify Tajweed or award lesson progress.',
                          ),
                        ],
                        if (_modelError != null) Text(_modelError!),
                      ],
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PracticeStatusBar extends StatelessWidget {
  const _PracticeStatusBar({
    required this.status,
    required this.showListen,
    required this.reviewMode,
    required this.attempts,
    required this.maxAttempts,
    required this.mood,
    required this.showMascot,
    required this.mascotKey,
    required this.animateMascot,
    required this.repeatedMisses,
    this.onOpenSettings,
  });

  final FocusedPracticeStatus status;
  final bool showListen;
  final bool reviewMode;
  final int attempts;
  final int maxAttempts;
  final QariMascotMood mood;
  final bool showMascot;
  final Key mascotKey;
  final bool animateMascot, repeatedMisses;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final message = switch (status) {
      FocusedPracticeStatus.permissionRequired =>
        'Allow the microphone to practise',
      FocusedPracticeStatus.permissionPermanentlyDenied =>
        'Microphone blocked in Android settings',
      FocusedPracticeStatus.ready =>
        showListen ? 'Listen, then have a go.' : 'Hold the button and speak',
      FocusedPracticeStatus.recording => 'Speak now - release when done',
      FocusedPracticeStatus.recorded => 'Recording saved',
      FocusedPracticeStatus.assessing => 'Checking your reading...',
      FocusedPracticeStatus.passed => 'MashaAllah! Well done.',
      FocusedPracticeStatus.demoFeedback =>
        'Demo feedback saved - no mastery recorded',
      FocusedPracticeStatus.modelReviewed => 'Model check ready to review',
      FocusedPracticeStatus.uncertain =>
        'Let’s record again. This did not use an attempt.',
      FocusedPracticeStatus.retry =>
        repeatedMisses
            ? 'Let’s listen once more, together.'
            : 'Let’s try that sound again',
      FocusedPracticeStatus.retryLimitReached =>
        'Ask a parent or Qari for help',
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showMascot)
          QariMascot(
            key: mascotKey,
            mood: mood,
            animate: animateMascot,
            width: 76,
            height: 84,
            portrait: true,
          ),
        if (showMascot) const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (reviewMode || attempts > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        reviewMode
                            ? 'Development review · no lesson progress saved'
                            : '$attempts of $maxAttempts tries used',
                        style: AppTextStyles.bodySmall(context),
                      ),
                    ),
                  if (onOpenSettings != null)
                    TextButton(
                      onPressed: onOpenSettings,
                      child: const Text('Settings'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class FocusedLetterDisplay extends StatelessWidget {
  const FocusedLetterDisplay({required this.item, this.height, super.key});

  final QaidaPracticeItem item;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final focusHeight = height ?? 230;
    final label = item.displayLabel;
    final hasLabel = label != item.arabicText;
    final wrapsLabel = label.length > 18;
    final labelHeight = wrapsLabel ? 56.0 : 28.0;
    final glyphInset = hasLabel ? labelHeight + AppSpacing.sm : 0.0;
    final cell = catalogCell(item.takhtiNumber, item.lessonId);
    final useSourceCell =
        cell != null && cell.mainArabicDisplay == item.arabicText;
    final hasGuideGlyphs = useSourceCell && cell.helperGlyphs.isNotEmpty;
    const arabicStyle = ConnectedQaidaArabic.focusedTextStyle;
    final arabic = useSourceCell
        ? ConnectedQaidaArabic(
            key: const ValueKey('focused-letter-value'),
            cell: cell,
            locked: false,
            takhtiNumber: item.takhtiNumber,
            focused: true,
          )
        : Text(
            item.arabicText,
            key: const ValueKey('focused-letter-value'),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            softWrap: false,
            style: arabicStyle.copyWith(
              color: QaidaHurufColorResolver.hurufColorForGroup(
                item.hurufColorGroup,
              ),
            ),
          );

    return AppCard(
      key: const ValueKey('focused-letter-display'),
      padding: const EdgeInsets.all(AppSpacing.md),
      backgroundColor: AppColors.surfaceLight,
      borderColor: AppColors.borderDefault,
      child: SizedBox(
        height: focusHeight,
        child: Stack(
          children: [
            Positioned.fill(
              key: const ValueKey('focused-letter-glyph-region'),
              top: glyphInset,
              bottom: glyphInset,
              child: Padding(
                padding: item.takhtiNumber >= 11
                    ? const EdgeInsets.all(AppSpacing.sm)
                    : EdgeInsets.zero,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: hasGuideGlyphs
                      ? arabic
                      : _CenteredArabicInk(
                          text: item.arabicText,
                          textScaler: MediaQuery.textScalerOf(context),
                          child: arabic,
                        ),
                ),
              ),
            ),
            if (hasLabel)
              Positioned(
                key: const ValueKey('focused-letter-label-region'),
                bottom: 0,
                left: 0,
                right: 0,
                height: labelHeight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: wrapsLabel ? 260 : null,
                    child: Text(
                      label.replaceFirstMapped(
                        RegExp(r'^[a-z]'),
                        (match) => match[0]!.toUpperCase(),
                      ),
                      textAlign: TextAlign.center,
                      maxLines: wrapsLabel ? 2 : 1,
                      softWrap: wrapsLabel,
                      style: AppTextStyles.headlineSmall(
                        context,
                      ).copyWith(fontSize: 18, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CenteredArabicInk extends StatefulWidget {
  const _CenteredArabicInk({
    required this.text,
    required this.textScaler,
    required this.child,
  });

  final String text;
  final TextScaler textScaler;
  final Widget child;

  @override
  State<_CenteredArabicInk> createState() => _CenteredArabicInkState();
}

class _CenteredArabicInkState extends State<_CenteredArabicInk> {
  late Future<double> _offset = _measureOffset();

  @override
  void didUpdateWidget(_CenteredArabicInk oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.textScaler != widget.textScaler) {
      _offset = _measureOffset();
    }
  }

  Future<double> _measureOffset() async {
    final painter = TextPainter(
      text: TextSpan(
        text: widget.text,
        style: ConnectedQaidaArabic.focusedTextStyle,
      ),
      textDirection: TextDirection.rtl,
      textScaler: widget.textScaler,
      maxLines: 1,
    )..layout();
    // Paragraph layout reports font metrics. Scan a small painted copy for
    // the visible bounds, including marks that extend past the line box.
    const scale = .25;
    final padding = painter.height / 2;
    final width = math.max(1, ((painter.width + 2 * padding) * scale).ceil());
    final height = math.max(1, ((painter.height + 2 * padding) * scale).ceil());
    final center = painter.height / 2;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    painter.paint(canvas, Offset(padding, padding));
    final picture = recorder.endRecording();
    painter.dispose();
    try {
      final image = picture.toImageSync(width, height);
      try {
        final pixels = (await image.toByteData())?.buffer.asUint8List();
        if (pixels == null) return 0;
        int? top;
        var bottom = 0;
        for (var y = 0; y < height; y++) {
          for (var x = 0; x < width; x++) {
            if (pixels[4 * (y * width + x) + 3] >= 32) {
              top ??= y;
              bottom = y + 1;
              break;
            }
          }
        }
        return top == null
            ? 0
            : center + padding - (top + bottom) / (2 * scale);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<double>(
      future: _offset,
      builder: (context, snapshot) => Transform.translate(
        offset: Offset(
          0,
          snapshot.connectionState == ConnectionState.done
              ? snapshot.data ?? 0
              : 0,
        ),
        child: widget.child,
      ),
    );
  }
}

class PracticeActionPanel extends StatelessWidget {
  const PracticeActionPanel({
    this.showListen = true,
    this.held = false,
    this.inputLevel = const AlwaysStoppedAnimation<double>(0),
    this.recordingSeconds = 0,
    required this.recording,
    required this.assessing,
    required this.hasRecording,
    required this.onListen,
    required this.onHoldStart,
    required this.onHoldEnd,
    required this.onHoldCancel,
    required this.onAccessibleTap,
    required this.onReplay,
    super.key,
  });

  final bool recording;
  final bool held;
  final int recordingSeconds;
  final ValueListenable<double> inputLevel;
  final bool showListen;
  final bool assessing;
  final bool hasRecording;
  final VoidCallback? onListen;
  final VoidCallback? onHoldStart;
  final VoidCallback onHoldEnd;
  final VoidCallback onHoldCancel;
  final VoidCallback? onAccessibleTap;
  final VoidCallback? onReplay;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showListen) ...[
          Expanded(
            flex: 3,
            child: PracticeActionButton(
              key: const ValueKey('listen-action'),
              label: 'Hear example',
              icon: Icons.volume_up_rounded,
              onPressed: onListen,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
        Expanded(
          flex: 4,
          child: HoldToSpeakButton(
            key: const ValueKey('hold-to-speak-action'),
            inputLevel: inputLevel,
            held: held,
            recordingSeconds: recordingSeconds,
            recording: recording,
            assessing: assessing,
            onHoldStart: onHoldStart,
            onHoldEnd: onHoldEnd,
            onHoldCancel: onHoldCancel,
            onAccessibleTap: onAccessibleTap,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          flex: 3,
          child: PracticeActionButton(
            key: const ValueKey('replay-action'),
            label: 'Hear mine',
            icon: Icons.replay_rounded,
            onPressed: hasRecording ? onReplay : null,
          ),
        ),
      ],
    );
  }
}

class HoldToSpeakButton extends StatelessWidget {
  const HoldToSpeakButton({
    this.inputLevel = const AlwaysStoppedAnimation<double>(0),
    this.held = false,
    this.recordingSeconds = 0,
    required this.recording,
    required this.assessing,
    required this.onHoldStart,
    required this.onHoldEnd,
    required this.onHoldCancel,
    required this.onAccessibleTap,
    super.key,
  });

  final bool recording;
  final bool held;
  final int recordingSeconds;
  final ValueListenable<double> inputLevel;
  final bool assessing;
  final VoidCallback? onHoldStart;
  final VoidCallback onHoldEnd;
  final VoidCallback onHoldCancel;
  final VoidCallback? onAccessibleTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onHoldStart != null && !assessing;
    final label = assessing
        ? 'Checking...'
        : recording
        ? 'Release to send'
        : held
        ? 'Opening mic…'
        : 'Hold to speak';

    return Semantics(
      button: true,
      enabled: enabled || recording || held,
      label: label,
      hint: assessing
          ? null
          : held && !recording
          ? 'Activate again to cancel before recording starts.'
          : recording
          ? 'Release to stop and send your recording.'
          : 'Press and hold while speaking. Release to send automatically. With a keyboard or screen reader, activate once to start and again to send.',
      onTap: onAccessibleTap,
      child: FocusableActionDetector(
        enabled: onAccessibleTap != null,
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false):
              ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space, includeRepeats: false):
              ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.enter): DoNothingIntent(),
          SingleActivator(LogicalKeyboardKey.space): DoNothingIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onAccessibleTap?.call();
              return null;
            },
          ),
        },
        child: Builder(
          builder: (context) => Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) {
              if (enabled) onHoldStart?.call();
            },
            onPointerUp: (_) => onHoldEnd(),
            onPointerCancel: (_) => onHoldCancel(),
            child: Column(
              children: [
                SizedBox(
                  width: 112,
                  height: 112,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ValueListenableBuilder<double>(
                        valueListenable: inputLevel,
                        builder: (context, level, _) => FittedBox(
                          child: VoiceLantern(
                            level: level,
                            held: held,
                            recording: recording,
                            assessing: assessing,
                            enabled: enabled || recording,
                          ),
                        ),
                      ),
                      if (Focus.of(context).hasFocus)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primaryDark,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (recording) ...[
                  const SizedBox(height: 4),
                  Tooltip(
                    message:
                        'Stops automatically after ${AudioRecordingService.recordingLimit.inSeconds} seconds',
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.borderDefault),
                      ),
                      child: Text(
                        '● 0:${recordingSeconds.toString().padLeft(2, '0')}',
                        key: const ValueKey('recording-duration'),
                        semanticsLabel:
                            '$recordingSeconds of ${AudioRecordingService.recordingLimit.inSeconds} seconds. Stops automatically.',
                        style: AppTextStyles.labelLarge(
                          context,
                        ).copyWith(color: AppColors.primaryDark),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                ExcludeSemantics(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: AppTextStyles.labelMedium(context).copyWith(
                      color: recording || enabled
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PracticeActionButton extends StatelessWidget {
  const PracticeActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    const backgroundColor = Colors.transparent;
    final foregroundColor = enabled ? AppColors.primary : AppColors.textHint;

    return Column(
      children: [
        SizedBox(
          width: 60,
          height: 60,
          child: IconButton(
            onPressed: onPressed,
            tooltip: label,
            style: IconButton.styleFrom(
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
              disabledBackgroundColor: Colors.transparent,
              side: BorderSide(
                color: enabled
                    ? AppColors.primaryDark
                    : AppColors.borderDefault,
              ),
              disabledForegroundColor: AppColors.textHint,
            ),
            icon: Icon(icon, size: 28),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelMedium(context).copyWith(
            color: enabled ? AppColors.textPrimary : AppColors.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class FeedbackPanel extends StatelessWidget {
  const FeedbackPanel({required this.result, super.key});
  final PronunciationResult result;
  @override
  Widget build(BuildContext context) => Text(
    result.isReviewed
        ? result.feedback
        : result.isDemo
        ? 'This reading wasn’t assessed.'
        : result.eligibleForMastery
        ? 'MashaAllah! Well done.'
        : result.modelDetails['combined_verdict'] == 'different'
        ? 'Listen once more, then try again.'
        : 'Let’s try another recording.',
    style: AppTextStyles.titleSmall(context),
  );
}
