import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/screens/focused_practice_screen.dart';
import 'package:ai_qari_project/features/lessons/widgets/voice_lantern.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'recording control carries input level and retains its hold action',
    (tester) async {
      final level = ValueNotifier<double>(0);
      addTearDown(level.dispose);
      var starts = 0, ends = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: PracticeActionPanel(
              inputLevel: level,
              recording: true,
              recordingSeconds: 3,
              assessing: false,
              hasRecording: false,
              onListen: null,
              onHoldStart: () => starts++,
              onHoldEnd: () => ends++,
              onHoldCancel: () {},
              onAccessibleTap: () {},
              onReplay: null,
            ),
          ),
        ),
      );
      expect(tester.widget<VoiceLantern>(find.byType(VoiceLantern)).level, 0);
      level.value = 0.7;
      await tester.pump();
      expect(tester.widget<VoiceLantern>(find.byType(VoiceLantern)).level, 0.7);
      expect(find.text('Release to send'), findsOneWidget);
      expect(find.text('● 0:03'), findsOneWidget);
      final timer = find.byKey(const ValueKey('recording-duration'));
      final control = find.byKey(const ValueKey('hold-to-speak-action'));
      expect(tester.getRect(control).contains(tester.getCenter(timer)), isTrue);
      expect(
        tester.getSize(find.byType(VoiceLantern)).width,
        greaterThan(tester.getSize(find.byType(IconButton).first).width),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('hold-to-speak-action'))),
      );
      await tester.pump();
      await gesture.up();
      expect((starts, ends), (1, 1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
