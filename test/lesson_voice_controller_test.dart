import 'package:ai_qari_project/shared/widgets/misc/qari_mascot.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_voice_controller.dart';
import 'package:ai_qari_project/features/lessons/widgets/lesson_voice_scope.dart';
import 'qari_mascot_test.dart' show result;

class VoicePlayer implements AudioPlayer {
  final positions = StreamController<Duration>.broadcast(sync: true);
  final completed = StreamController<void>.broadcast(sync: true);
  final states = StreamController<PlayerState>.broadcast(sync: true);
  final calls = <String>[];
  Completer<void>? startBarrier;
  bool fail = false;
  bool failStop = false;
  @override
  Stream<Duration> get onPositionChanged => positions.stream;
  @override
  Stream<void> get onPlayerComplete => completed.stream;
  @override
  Stream<PlayerState> get onPlayerStateChanged => states.stream;
  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    calls.add('play');
    if (fail) throw StateError('unavailable');
    await startBarrier?.future;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    if (failStop) throw StateError('stop failed');
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const clip = LessonVoiceClip('test.mp3', 'Hello', [0, .8, 0, .4], 40);
  late VoicePlayer player;
  late LessonVoiceSession session;
  late LessonVoiceController controller;
  setUp(() {
    player = VoicePlayer();
    session = LessonVoiceSession();
    controller = LessonVoiceController(
      player: player,
      session: session,
      loadClip: (_) async => clip,
    );
  });
  tearDown(() async {
    controller.dispose();
    await player.positions.close();
    await player.completed.close();
    await player.states.close();
    session.dispose();
  });

  test(
    'speech envelope follows playback and closes during pauses and completion',
    () async {
      await controller.playEvent(LessonVoiceEvent.greeting);
      expect(controller.mouth, 0);
      player.positions.add(const Duration(milliseconds: 45));
      expect(controller.mouth, .8);
      player.positions.add(const Duration(milliseconds: 85));
      expect(controller.mouth, 0);
      player.positions.add(const Duration(milliseconds: 125));
      expect(controller.mouth, .4);
      player.completed.add(null);
      expect(controller.mouth, 0);
      expect(controller.playing, false);
      player.positions.add(const Duration(milliseconds: 45));
      expect(controller.mouth, 0);
    },
  );
  test('deduplicates results but permits explicit replay', () async {
    await controller.playEvent(LessonVoiceEvent.retryKind, onceKey: 'result/1');
    await controller.playEvent(LessonVoiceEvent.retryKind, onceKey: 'result/1');
    expect(player.calls.where((v) => v == 'play'), hasLength(1));
    await controller.replay();
    expect(player.calls.where((v) => v == 'play'), hasLength(2));
  });
  test(
    'greeting is once per child across lesson routes in an app run',
    () async {
      await controller.greetChild('child-1');
      controller.setActive(false);
      controller.dispose();
      controller = LessonVoiceController(
        player: player,
        session: session,
        loadClip: (_) async => clip,
      );
      await controller.greetChild('child-1');
      expect(controller.canReplay, false);
      await controller.greetChild('child-2');
      await controller.greetChild('child-1');
      await controller.greetChild('child-2');
      expect(player.calls.where((v) => v == 'play'), hasLength(2));
    },
  );
  test('a new app run allows the same child greeting again', () async {
    await controller.greetChild('child-1');
    controller.dispose();
    session.dispose();
    session = LessonVoiceSession();
    controller = LessonVoiceController(
      player: player,
      session: session,
      loadClip: (_) async => clip,
    );
    await controller.greetChild('child-1');
    expect(player.calls.where((v) => v == 'play'), hasLength(2));
  });
  test('an inactive route does not consume the child greeting', () async {
    controller.setActive(false);
    await controller.greetChild('child-1');
    controller.setActive(true);
    await controller.greetChild('child-1');
    expect(player.calls.where((v) => v == 'play'), hasLength(1));
  });
  test(
    'mute is session-wide and cancels speech without replaying on unmute',
    () async {
      await controller.playEvent(LessonVoiceEvent.greeting);
      session.toggleMute();
      await Future<void>.delayed(Duration.zero);
      expect(controller.playing, false);
      await controller.playEvent(LessonVoiceEvent.retryKind);
      session.toggleMute();
      expect(player.calls.where((v) => v == 'play'), hasLength(1));
    },
  );
  test('navigation cancels a pending asset load', () async {
    controller.dispose();
    final loading = Completer<LessonVoiceClip>();
    controller = LessonVoiceController(
      player: player,
      session: session,
      loadClip: (_) => loading.future,
    );
    final playing = controller.playEvent(LessonVoiceEvent.greeting);
    controller.setActive(false);
    loading.complete(clip);
    await playing;
    expect(player.calls, isNot(contains('play')));
  });
  test('recording waits for a pending platform start then stop', () async {
    player.startBarrier = Completer<void>();
    final playing = controller.playEvent(LessonVoiceEvent.greeting);
    await Future<void>.delayed(Duration.zero);
    var recording = false;
    final stopped = controller.stop().then((_) {
      recording = true;
    });
    expect(recording, false);
    player.startBarrier!.complete();
    await playing;
    await stopped;
    expect(player.calls, ['stop', 'play', 'stop']);
    expect(recording, true);
    expect(controller.mouth, 0);
  });
  test('a failed native stop does not authorize microphone capture', () async {
    player.failStop = true;
    await expectLater(controller.stopBeforeAudio(), throwsStateError);
  });
  test(
    'asynchronous player errors close the mouth and stop playback',
    () async {
      await controller.playEvent(LessonVoiceEvent.greeting);
      player.positions.add(const Duration(milliseconds: 45));
      expect(controller.mouth, .8);
      player.positions.addError(StateError('decoder failed'));
      await Future<void>.delayed(Duration.zero);
      expect(controller.mouth, 0);
      expect(controller.playing, false);
    },
  );
  test(
    'failure and unsupported events preserve silent usable feedback',
    () async {
      player.fail = true;
      await controller.playEvent(LessonVoiceEvent.greeting);
      expect(controller.playing, false);
      await controller.playEvent(null, onceKey: 'uncertain/1');
      expect(controller.canReplay, false);
      expect(controller.mouth, 0);
    },
  );
  test(
    'result selection never misstates success, uncertainty or attempt limit',
    () {
      LessonVoiceEvent? choose(
        String verdict, {
        bool retry = true,
        int misses = 1,
        bool demo = false,
      }) => voiceForResult(
        result('id', verdict: verdict, demo: demo),
        canRetry: retry,
        consecutiveMisses: misses,
      );
      expect(choose('match'), LessonVoiceEvent.success);
      expect(choose('match', retry: false), LessonVoiceEvent.success);
      expect(choose('uncertain'), null);
      expect(choose('different', demo: true), null);
      expect(choose('different', retry: false), null);
      expect(choose('different'), LessonVoiceEvent.retryKind);
      expect(choose('different', misses: 2), LessonVoiceEvent.retryShort);
      expect(choose('different', misses: 3), LessonVoiceEvent.tricky);
    },
  );

  testWidgets('covered routes stop speech and returning does not autoplay', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: LessonVoiceHost(
          controller: controller,
          child: const Scaffold(
            body: Center(child: QariMascot(animate: false)),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => controller.playEvent(LessonVoiceEvent.greeting),
    );
    await tester.pump();
    expect(controller.playing, true);
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Other page')),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.playing, false);
    expect(controller.mouth, 0);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(player.calls.where((v) => v == 'play'), hasLength(1));
    expect(controller.canReplay, false);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('character tap replays only within the current page visit', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LessonVoiceHost(
          controller: controller,
          child: const Scaffold(
            body: Center(child: QariMascot(animate: false)),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => controller.playEvent(LessonVoiceEvent.greeting),
    );
    await tester.pumpAndSettle();
    expect(find.byType(IconButton), findsNothing);
    expect(find.text('Hello'), findsNothing);
    await tester.tap(find.byType(QariMascot));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(player.calls.where((v) => v == 'play'), hasLength(2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(controller.playing, false);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(controller.canReplay, false);
    expect(find.byType(InkWell), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('returning to a lesson does not repeat its child greeting', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: LessonVoiceHost(
          controller: controller,
          onReenter: () {
            unawaited(controller.greetChild('child-1'));
          },
          child: const Scaffold(
            body: Center(child: QariMascot(animate: false)),
          ),
        ),
      ),
    );
    await tester.runAsync(() => controller.greetChild('child-1'));
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    expect(controller.canReplay, false);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(player.calls.where((v) => v == 'play'), hasLength(1));
    expect(controller.canReplay, false);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
