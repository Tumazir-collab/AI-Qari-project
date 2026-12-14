import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/screens/focused_practice_screen.dart';
import 'package:ai_qari_project/shared/theme/app_spacing.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final arabicFontLoader = FontLoader('AmiriQuran')
      ..addFont(rootBundle.load('fonts/AmiriQuran-Regular.ttf'));
    await arabicFontLoader.load();
  });

  const alif = QaidaPracticeItem(
    id: 'alif-1',
    lessonId: 'takhti-1',
    takhtiNumber: 1,
    arabicText: '\u0627',
    transliteration: 'alif',
    orderIndex: 0,
    status: QaidaPracticeItemStatus.current,
  );

  testWidgets('focused Alif is prominent in a compact card', (tester) async {
    _setMobileViewport(tester);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: FocusedLetterDisplay(item: alif),
          ),
        ),
      ),
    );

    final glyph = find.byKey(const ValueKey('focused-letter-value'));
    final letter = tester.widget<Text>(glyph);
    final card = find.byKey(const ValueKey('focused-letter-display'));
    final cardHeight = tester.getSize(card).height;
    expect(letter.data, '\u0627');
    expect(letter.style?.fontFamily, 'AmiriQuran');
    expect(letter.style?.fontFamilyFallback, ['NotoNaskhArabic']);
    expect(letter.style?.fontWeight, FontWeight.w400);
    expect(find.text('Alif'), findsOneWidget);
    expect(cardHeight, inInclusiveRange(240, 280));
    expect(tester.getRect(glyph).height, greaterThan(cardHeight / 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('marked yaa keeps Naskh shaping clear of its label', (
    tester,
  ) async {
    _setMobileViewport(tester);
    const markedYaa = QaidaPracticeItem(
      id: 'yaa-1',
      lessonId: 'takhti-7',
      takhtiNumber: 7,
      arabicText: '\u06cc\u0670',
      hurufColorGroup: QaidaColorGroup.black,
      orderIndex: 0,
      status: QaidaPracticeItemStatus.current,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: FocusedLetterDisplay(item: markedYaa),
          ),
        ),
      ),
    );

    final glyph = find.byKey(const ValueKey('focused-letter-value'));
    final label = find.text('Yaa');
    final glyphRegion = find.byKey(
      const ValueKey('focused-letter-glyph-region'),
    );
    final labelRegion = find.byKey(
      const ValueKey('focused-letter-label-region'),
    );
    expect(markedYaa.displayLabel, 'yaa');
    expect(tester.widget<Text>(glyph).style?.fontFamily, 'AmiriQuran');
    expect(
      tester.getBottomLeft(glyph).dy,
      lessThan(tester.getTopLeft(label).dy),
    );
    expect(
      tester.getTopLeft(labelRegion).dy - tester.getBottomLeft(glyphRegion).dy,
      greaterThanOrEqualTo(AppSpacing.sm),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('long Arabic and Roman words stay inside the larger card', (
    tester,
  ) async {
    _setMobileViewport(tester);
    const word = QaidaPracticeItem(
      id: 'word-1',
      lessonId: 'takhti-9',
      takhtiNumber: 9,
      arabicText:
          '\u0627\u0644\u0631\u064e\u0651\u062d\u0652\u0645\u064e\u0670\u0646\u064f',
      transliteration: 'ar-Rahman',
      orderIndex: 0,
      status: QaidaPracticeItemStatus.current,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: FocusedLetterDisplay(item: word, height: 300),
          ),
        ),
      ),
    );

    final cardRect = tester.getRect(
      find.byKey(const ValueKey('focused-letter-display')),
    );
    final arabicRect = tester.getRect(
      find.byKey(const ValueKey('focused-letter-value')),
    );
    final romanRect = tester.getRect(find.text('Ar-Rahman'));
    expect(cardRect.contains(arabicRect.topLeft), isTrue);
    expect(cardRect.contains(arabicRect.bottomRight), isTrue);
    expect(cardRect.contains(romanRect.topLeft), isTrue);
    expect(cardRect.contains(romanRect.bottomRight), isTrue);
    expect(tester.widget<Text>(find.text('Ar-Rahman')).style?.fontSize, 18);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one hold action records and releases in the practice row', (
    tester,
  ) async {
    _setMobileViewport(tester);
    var listened = false;
    var recordingStarted = false;
    var recordingEnded = false;
    var recordingCancelled = false;
    var replayed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: PracticeActionPanel(
              recording: false,
              assessing: false,
              hasRecording: true,
              onListen: () => listened = true,
              onHoldStart: () => recordingStarted = true,
              onHoldEnd: () => recordingEnded = true,
              onHoldCancel: () => recordingCancelled = true,
              onAccessibleTap: () {},
              onReplay: () => replayed = true,
            ),
          ),
        ),
      ),
    );

    final listen = find.byKey(const ValueKey('listen-action'));
    final record = find.byKey(const ValueKey('hold-to-speak-action'));
    final replay = find.byKey(const ValueKey('replay-action'));

    final listenCenter = tester.getCenter(listen);
    final recordCenter = tester.getCenter(record);
    final replayCenter = tester.getCenter(replay);
    expect(listenCenter.dy, closeTo(recordCenter.dy, 0.1));
    expect(recordCenter.dy, closeTo(replayCenter.dy, 0.1));
    expect(listenCenter.dx, lessThan(recordCenter.dx));
    expect(recordCenter.dx, lessThan(replayCenter.dx));
    expect(find.text('Submit for feedback'), findsNothing);

    await tester.tap(_iconButtonInside(listen));
    await tester.tap(_iconButtonInside(replay));
    final gesture = await tester.startGesture(tester.getCenter(record));
    await tester.pump();
    expect(recordingStarted, isTrue);
    expect(recordingEnded, isFalse);
    await gesture.up();
    await tester.pump();

    expect(listened, isTrue);
    expect(recordingEnded, isTrue);
    expect(recordingCancelled, isFalse);
    expect(replayed, isTrue);
    expect(tester.takeException(), isNull);
  });
}

Finder _iconButtonInside(Finder parent) {
  return find.descendant(of: parent, matching: find.byType(IconButton));
}

void _setMobileViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}
