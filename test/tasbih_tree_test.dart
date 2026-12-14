import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/devotions_screen.dart';
import 'package:ai_qari_project/features/explore/screens/tasbih_tree.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final pulses = <MethodCall>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    pulses.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('ai_qari/explore'), (
          call,
        ) async {
          pulses.add(call);
          return true;
        });
  });
  setUpAll(() async {
    for (final (name, path) in [
      ('Roboto', 'fonts/Roboto-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(name)..addFont(rootBundle.load(path))).load();
    }
  });

  testWidgets('each count adds visible foliage; undo removes the last growth', (
    tester,
  ) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 340,
                height: 340,
                child: ValueListenableBuilder(
                  valueListenable: count,
                  builder: (context, value, _) => TasbihTree(
                    count: value,
                    target: 33,
                    onTap: () => count.value++,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bare = await _greenPixels(tester, key);
    await _capture(tester, key, 'tree-bare');
    await tester.tap(find.byType(TasbihTree));
    await tester.pumpAndSettle();
    final one = await _greenPixels(tester, key);
    expect(one, greaterThan(bare));
    expect(find.text('1'), findsOneWidget);
    await _capture(tester, key, 'tree-one');
    count.value = 33;
    await tester.pumpAndSettle();
    final grown = await _greenPixels(tester, key);
    expect(grown, greaterThan(one));
    await _capture(tester, key, 'tree-33');
    count.value = 32;
    await tester.pumpAndSettle();
    expect(await _greenPixels(tester, key), lessThan(grown));
    count.value = 100;
    await tester.pumpAndSettle();
    await _capture(tester, key, 'tree-100');
    count.value = 160;
    await tester.pumpAndSettle();
    final at160 = await _greenPixels(tester, key);
    count.value = 161;
    await tester.pumpAndSettle();
    expect(await _greenPixels(tester, key), greaterThan(at160));
    await _capture(tester, key, 'tree-161');
    count.value = 1000;
    await tester.pumpAndSettle();
    final at1000 = await _pixels(tester, key);
    count.value = 1001;
    await tester.pumpAndSettle();
    expect(await _pixels(tester, key), isNot(orderedEquals(at1000)));
    await _capture(tester, key, 'tree-1001');
    count.value = 1000;
    await tester.pumpAndSettle();
    _expectPixelParity(await _pixels(tester, key), at1000);
    count.value = 9999;
    await tester.pump(const Duration(milliseconds: 50));
    count.value = 100;
    await tester.pump(const Duration(milliseconds: 50));
    count.value = 10000;
    await tester.pumpAndSettle();
    expect(find.text('10000'), findsOneWidget);
    await _capture(tester, key, 'tree-10000');
    final at10000 = await _pixels(tester, key);
    count.value = 9999;
    await tester.pumpAndSettle();
    expect(await _pixels(tester, key), isNot(orderedEquals(at10000)));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'normal phone counter fits without scrolling and history starts collapsed',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      await store.change('preferences', 'tasbih', {'haptic': false});
      await store.change('counter', 'old', {
        'count': 12,
        'label': 'Previous dhikr',
        'target': 33,
      });
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: _harness(store)),
      );
      await tester.pumpAndSettle();
      final scrolling = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(scrolling.position.maxScrollExtent, lessThanOrEqualTo(1));
      expect(find.text('Previous dhikr').hitTestable(), findsNothing);
      await _capture(tester, key, 'phone-tree-counter');
      await tester.tap(find.byKey(const ValueKey('tasbih-tree')));
      await tester.pumpAndSettle();
      final id = store.value('preferences', 'tasbih')['session'] as String;
      expect(store.value('counter', id)['count'], 1);
      expect(pulses.where((c) => c.method == 'hapticPulse'), isEmpty);
      await tester.tap(find.byKey(const ValueKey('tasbih-history')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Previous dhikr'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Previous dhikr'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'goal buttons stay aligned and persist preset and custom selections',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      await store.change('preferences', 'tasbih', {
        'haptic': false,
        'session': 'active',
        'target': 33,
      });
      await store.change('counter', 'active', {'count': 5});
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: _harness(store)),
      );
      await tester.pumpAndSettle();
      final goals = [
        for (final id in ['33', '100', 'custom'])
          find.byKey(ValueKey('tasbih-goal-$id')),
      ];
      void checkAlignment() {
        final first = tester.getRect(goals.first);
        for (final goal in goals.skip(1)) {
          final rect = tester.getRect(goal);
          expect(rect.width, closeTo(first.width, .01));
          expect(rect.height, closeTo(first.height, .01));
          expect(rect.top, first.top);
        }
      }

      checkAlignment();
      expect(
        tester.getSemantics(goals.first).flagsCollection.isSelected,
        ui.Tristate.isTrue,
      );
      await tester.tap(goals[1]);
      await tester.pumpAndSettle();
      expect(store.value('preferences', 'tasbih')['target'], 100);
      expect(
        tester.getSemantics(goals[1]).flagsCollection.isSelected,
        ui.Tristate.isTrue,
      );
      checkAlignment();
      await tester.tap(goals.last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        '10000',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(store.value('preferences', 'tasbih')['target'], 10000);
      expect(store.value('counter', 'active')['count'], 5);
      expect(
        tester.getSemantics(goals.last).flagsCollection.isSelected,
        ui.Tristate.isTrue,
      );
      checkAlignment();
      await _capture(tester, key, 'phone-custom-goal');
      await tester.pumpWidget(const SizedBox());
      semantics.dispose();
    },
  );

  testWidgets(
    'tree taps have no rectangular ink and support keyboard activation',
    (tester) async {
      var count = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 340,
            height: 340,
            child: TasbihTree(count: 0, target: 33, onTap: () => count++),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(TasbihTree),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(TasbihTree),
          matching: find.byType(Material),
        ),
        findsNothing,
      );
      await tester.tap(find.byType(TasbihTree));
      expect(count, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(count, 2);
    },
  );

  testWidgets(
    'saving a tap preserves label and goal appearance and guards overlapping actions',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = _HeldExploreStore();
      addTearDown(store.dispose);
      await store.ready;
      await store.change('preferences', 'tasbih', {
        'haptic': false,
        'session': 'active',
        'target': 33,
      });
      await tester.pumpWidget(_harness(store));
      await tester.pumpAndSettle();
      final settings = find.byKey(const ValueKey('tasbih-settings'));
      await tester.ensureVisible(settings);
      await tester.tap(settings);
      await tester.pumpAndSettle();
      final vibration = find.widgetWithText(SwitchListTile, 'Vibration');
      expect(tester.widget<SwitchListTile>(vibration).onChanged, isNotNull);
      await tester.ensureVisible(find.byKey(const ValueKey('tasbih-tree')));
      await tester.pumpAndSettle();
      final label = find.byType(TextFormField).first;
      final field = tester.widget<TextFormField>(label);
      field.controller!.selection = const TextSelection.collapsed(offset: 3);
      store.hold = Completer<void>();
      await tester.tap(find.byKey(const ValueKey('tasbih-tree')));
      await tester.pump();
      expect(tester.widget<TextFormField>(label).enabled, isTrue);
      final savingSwitch = tester.widget<SwitchListTile>(vibration);
      expect(savingSwitch.onChanged, isNotNull);
      expect(savingSwitch.value, isFalse);
      savingSwitch.onChanged!(true);
      expect(store.value('preferences', 'tasbih')['haptic'], isFalse);
      expect(field.controller!.selection.baseOffset, 3);
      for (final id in ['33', '100', 'custom']) {
        final button = find.descendant(
          of: find.byKey(ValueKey('tasbih-goal-$id')),
          matching: find.byType(FilledButton),
        );
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      }
      await tester.enterText(label, 'New dhikr');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.ensureVisible(find.byKey(const ValueKey('tasbih-goal-100')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tasbih-goal-100')));
      await tester.ensureVisible(find.byKey(const ValueKey('tasbih-tree')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tasbih-tree')));
      expect(store.value('preferences', 'tasbih')['target'], 33);
      store.hold!.complete();
      await tester.pumpAndSettle();
      expect(store.value('counter', 'active')['count'], 1);
      expect(field.controller!.text, 'New dhikr');
      expect(store.pending.where((op) => op['kind'] == 'counter').length, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'disclosures scroll without shrinking the tree and expose their full contents',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      for (var i = 0; i < 14; i++) {
        await store.change('counter', 'old-$i', {
          'label': 'Session $i',
          'count': i,
        });
      }
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: _harness(store)),
      );
      await tester.pumpAndSettle();
      final tree = find.byKey(const ValueKey('tasbih-tree'));
      final before = tester.getSize(tree);
      await tester.tap(find.byKey(const ValueKey('tasbih-settings')));
      await tester.pumpAndSettle();
      expect(tester.getSize(tree), before);
      await _capture(tester, key, 'phone-settings-open');
      final history = find.byKey(const ValueKey('tasbih-history'));
      await tester.ensureVisible(history);
      await tester.pumpAndSettle();
      await tester.tap(history);
      await tester.pumpAndSettle();
      expect(tester.getSize(tree), before);
      await tester.ensureVisible(find.text('Session 0'));
      await tester.pumpAndSettle();
      expect(find.text('Session 0').hitTestable(), findsOneWidget);
      await _capture(tester, key, 'phone-history-open');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('large text disclosures remain fully reachable without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = ExploreStore(parentId: null);
    addTearDown(store.dispose);
    await store.ready;
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: _harness(store, textScale: 2)),
    );
    await tester.pumpAndSettle();
    final settings = find.byKey(const ValueKey('tasbih-settings'));
    await tester.ensureVisible(settings);
    await tester.pumpAndSettle();
    await tester.tap(settings);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.text(
        'Your target is a personal counting goal, not a prescribed religious count.',
      ),
    );
    await tester.pumpAndSettle();
    await _capture(tester, key, 'large-text-settings-open');
    final history = find.byKey(const ValueKey('tasbih-history'));
    await tester.ensureVisible(history);
    await tester.pumpAndSettle();
    await tester.tap(history);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.text('Your counting sessions will appear here.'),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Your counting sessions will appear here.').hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduced motion count updates settle immediately', (
    tester,
  ) async {
    final count = ValueNotifier(160);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: SizedBox(
            width: 340,
            height: 340,
            child: ValueListenableBuilder(
              valueListenable: count,
              builder: (context, value, _) =>
                  TasbihTree(count: value, target: 10000, onTap: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    count.value = 161;
    await tester.pump();
    expect(find.text('161'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets(
    'bitmap cache preserves uncached foliage through count, undo, resize and DPR changes',
    (tester) async {
      final created = <ui.Image>[];
      final live = <ui.Image>{};
      var maximumLive = 0;
      final onCreate = ui.Image.onCreate, onDispose = ui.Image.onDispose;
      ui.Image.onCreate = (image) {
        onCreate?.call(image);
        created.add(image);
        live.add(image);
        if (live.length > maximumLive) maximumLive = live.length;
      };
      ui.Image.onDispose = (image) {
        onDispose?.call(image);
        live.remove(image);
      };
      addTearDown(() {
        ui.Image.onCreate = onCreate;
        ui.Image.onDispose = onDispose;
      });
      final count = ValueNotifier(1000);
      addTearDown(count.dispose);
      var size = const Size(340, 400);
      var ratio = 1.0;
      Future<void> mount({Key? key}) => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              devicePixelRatio: ratio,
              disableAnimations: true,
            ),
            child: Center(
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: ValueListenableBuilder(
                  valueListenable: count,
                  builder: (context, value, _) => TasbihTree(
                    key: key,
                    count: value,
                    target: 10000,
                    onTap: () {},
                    debugUseBitmapCache: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      CustomPainter painter() => tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(TasbihTree),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!;
      await mount();
      final original = await _paintPixels(tester, painter(), size, ratio);
      await _flushTreeCache(tester);
      expect((painter() as dynamic).cachedImage, isNotNull);
      _expectPixelParity(
        await _paintPixels(tester, painter(), size, ratio),
        original,
      );
      for (final value in [1001, 1000, 10000, 9999, 161, 160]) {
        count.value = value;
        await tester.pump();
        await _flushTreeCache(tester);
        final cached = await _paintPixels(tester, painter(), size, ratio);
        await mount(key: UniqueKey());
        final uncached = await _paintPixels(tester, painter(), size, ratio);
        _expectPixelParity(cached, uncached);
        await _flushTreeCache(tester);
      }
      final oldImage = (painter() as dynamic).cachedImage as ui.Image;
      size = const Size(260, 300);
      ratio = 2;
      await mount(key: tester.widget<TasbihTree>(find.byType(TasbihTree)).key);
      final resized = await _paintPixels(tester, painter(), size, ratio);
      await _flushTreeCache(tester);
      final image = (painter() as dynamic).cachedImage as ui.Image;
      expect(image.width, 520);
      expect(image.height, 600);
      expect(oldImage.debugDisposed, isTrue);
      _expectPixelParity(
        await _paintPixels(tester, painter(), size, ratio),
        resized,
      );
      count.value = 10000;
      await tester.pump();
      count.value = 10001;
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      expect(image.debugDisposed, isTrue);
      expect(created.every((image) => image.debugDisposed), isTrue);
      expect(maximumLive, lessThanOrEqualTo(5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'successive fractional-DPR cache copies keep trunk and plaque fixed',
    (tester) async {
      final count = ValueNotifier(256);
      addTearDown(count.dispose);
      var size = const Size(333.1, 397.4);
      var ratio = 2.625;
      const cachedKey = ValueKey('cached-tree');
      const directKey = ValueKey('direct-tree');
      Future<void> mount() => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              devicePixelRatio: ratio,
              disableAnimations: true,
            ),
            child: Center(
              child: ValueListenableBuilder(
                valueListenable: count,
                builder: (context, value, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final key in [cachedKey, directKey])
                      SizedBox(
                        width: size.width,
                        height: size.height,
                        child: TasbihTree(
                          key: key,
                          count: value,
                          target: 10000,
                          onTap: () {},
                          debugUseBitmapCache: key == directKey ? false : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      CustomPainter painter(Key key) => tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!;
      late List<int> fixedWood;
      Future<List<int>> checkParity() async {
        final cached = painter(cachedKey);
        expect((cached as dynamic).cachedImage, isNotNull);
        expect((cached as dynamic).cachedCount, count.value);
        final pixels = await _paintPixels(tester, cached, size, ratio);
        expect(
          _lowerTrunkAndPlaquePixels(pixels, size, ratio),
          orderedEquals(fixedWood),
          reason: 'The trunk and plaque moved at count ${count.value}',
        );
        _expectPixelParity(
          pixels,
          await _paintPixels(tester, painter(directKey), size, ratio),
          meanTolerance: .1,
          changedFractionTolerance: .01,
        );
        return pixels;
      }

      await mount();
      await _flushTreeCache(tester);
      expect((painter(cachedKey) as dynamic).cachedImage, isNull);
      count.value = 257;
      await tester.pump();
      await _flushTreeCache(tester);
      fixedWood = _lowerTrunkAndPlaquePixels(
        await _paintPixels(tester, painter(cachedKey), size, ratio),
        size,
        ratio,
      );
      for (var value = 258; value <= 400; value++) {
        count.value = value;
        await tester.pump();
        // Check successive copies for cumulative rounding drift.
        await _flushTreeCache(tester);
        expect((painter(cachedKey) as dynamic).cachedCount, value);
        if ([299, 367, 400].contains(value)) await checkParity();
      }
      count.value = 399;
      await tester.pump();
      await _flushTreeCache(tester);
      await checkParity();
      final oldImage = (painter(cachedKey) as dynamic).cachedImage as ui.Image;
      size = const Size(279.35, 361.65);
      ratio = 1.75;
      await mount();
      await _flushTreeCache(tester);
      expect(oldImage.debugDisposed, isTrue);
      fixedWood = _lowerTrunkAndPlaquePixels(
        await _paintPixels(tester, painter(cachedKey), size, ratio),
        size,
        ratio,
      );
      await checkParity();
      for (var value = 1000; value <= 1010; value++) {
        count.value = value;
        await tester.pump();
        await _flushTreeCache(tester);
      }
      await checkParity();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'landscape large-text goals and actions share rows when width permits',
    (tester) async {
      tester.view.physicalSize = const Size(740, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      await tester.pumpWidget(_harness(store, textScale: 2));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('tasbih-goal-33'))).dy,
        tester.getTopLeft(find.byKey(const ValueKey('tasbih-goal-custom'))).dy,
      );
      expect(
        tester.getTopLeft(find.text('Undo')).dy,
        tester.getTopLeft(find.text('New session')).dy,
      );
      await tester.ensureVisible(find.text('New session'));
      await tester.pumpAndSettle();
      expect(find.text('New session').hitTestable(), findsOneWidget);
      await tester.tap(find.text('New session'));
      await tester.pumpAndSettle();
      expect(find.text('Start a new session?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'profile benchmark can compare the direct painter without allocating a cache',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 340,
            height: 400,
            child: TasbihTree(
              count: 100,
              target: 10000,
              onTap: () {},
              debugUseBitmapCache: false,
            ),
          ),
        ),
      );
      await _flushTreeCache(tester);
      final painter = tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(TasbihTree),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!;
      expect((painter as dynamic).cachedImage, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'small canopies stay direct and crossing the cache threshold preserves count and disposes its image',
    (tester) async {
      final count = ValueNotifier(256);
      addTearDown(count.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 340,
            height: 400,
            child: ValueListenableBuilder(
              valueListenable: count,
              builder: (context, value, _) =>
                  TasbihTree(count: value, target: 10000, onTap: () {}),
            ),
          ),
        ),
      );
      CustomPainter painter() => tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(TasbihTree),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!;
      await _flushTreeCache(tester);
      expect((painter() as dynamic).cachedImage, isNull);
      count.value = 257;
      await tester.pump();
      await _flushTreeCache(tester);
      final image = (painter() as dynamic).cachedImage as ui.Image;
      expect(find.text('257'), findsOneWidget);
      count.value = 256;
      await tester.pumpAndSettle();
      expect((painter() as dynamic).cachedImage, isNull);
      expect(image.debugDisposed, isTrue);
      expect(find.text('256'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'enabled vibration reaches the native pulse after a saved count',
    (tester) async {
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      await store.change('preferences', 'tasbih', {
        'haptic': true,
        'target': 1,
      });
      await tester.pumpWidget(_harness(store));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('tasbih-tree')));
      await tester.tap(find.byKey(const ValueKey('tasbih-tree')));
      await tester.pumpAndSettle();
      expect(pulses.singleWhere((c) => c.method == 'hapticPulse').arguments, {
        'complete': true,
      });
      expect(
        store.records.values.singleWhere(
          (r) => r['kind'] == 'counter',
        )['value']['count'],
        1,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}

Widget _harness(ExploreStore store, {double textScale = 1}) => ProviderScope(
  overrides: [exploreStoreProvider.overrideWithValue(store)],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: const TasbihScreen(),
  ),
);

Future<int> _greenPixels(WidgetTester tester, GlobalKey key) async {
  return (await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    var green = 0;
    for (var y = 0; y < image.height * .7; y++) {
      for (var x = 0; x < image.width; x++) {
        final i = (y * image.width + x) * 4,
            r = bytes!.getUint8(i),
            g = bytes.getUint8(i + 1),
            b = bytes.getUint8(i + 2);
        if (g > r * 1.1 && g > b * 1.1 && g < 220) green++;
      }
    }
    image.dispose();
    return green;
  }))!;
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('.impeccable/review/explore-v10040')
      ..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

class _HeldExploreStore extends ExploreStore {
  _HeldExploreStore() : super(parentId: null);
  Completer<void>? hold;
  @override
  Future<void> change(
    String kind,
    String id,
    Map<String, dynamic> data, {
    int? delta,
  }) async {
    if (kind == 'counter' && hold != null) await hold!.future;
    await super.change(kind, id, data, delta: delta);
  }
}

Future<List<int>> _pixels(WidgetTester tester, GlobalKey key) async =>
    (await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final pixels = bytes!.buffer
          .asUint8List(0, image.width * (image.height * .7).floor() * 4)
          .toList();
      image.dispose();
      return pixels;
    }))!;

Future<void> _flushTreeCache(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 30)),
  );
  await tester.pumpAndSettle();
}

Future<List<int>> _paintPixels(
  WidgetTester tester,
  CustomPainter painter,
  Size size,
  double ratio,
) async => (await tester.runAsync(() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(ratio);
  canvas.drawColor(const Color(0xFFEDF7F8), BlendMode.src);
  painter.paint(canvas, size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (size.width * ratio).ceil(),
    (size.height * ratio).ceil(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final pixels = bytes!.buffer
      .asUint8List(bytes.offsetInBytes, bytes.lengthInBytes)
      .toList();
  image.dispose();
  picture.dispose();
  return pixels;
}))!;

List<int> _lowerTrunkAndPlaquePixels(
  List<int> pixels,
  Size size,
  double ratio,
) {
  final width = (size.width * ratio).ceil();
  final firstRow = (size.height * .76 * ratio).ceil();
  final lastRow = (size.height * .95 * ratio).floor();
  return pixels.sublist(firstRow * width * 4, lastRow * width * 4);
}

void _expectPixelParity(
  List<int> actual,
  List<int> expected, {
  double meanTolerance = .05,
  double changedFractionTolerance = .001,
}) {
  expect(actual.length, expected.length);
  var differenceSum = 0, changed = 0;
  const background = [237, 247, 248];
  for (var i = 0; i < actual.length; i += 4) {
    var worst = 0;
    for (var channel = 0; channel < 3; channel++) {
      final a =
          (actual[i + channel] * actual[i + 3] +
              background[channel] * (255 - actual[i + 3])) ~/
          255;
      final b =
          (expected[i + channel] * expected[i + 3] +
              background[channel] * (255 - expected[i + 3])) ~/
          255;
      final difference = (a - b).abs();
      differenceSum += difference;
      if (difference > worst) worst = difference;
    }
    if (worst > 4) changed++;
  }
  final mean = differenceSum / (actual.length / 4 * 3);
  final fraction = changed / (actual.length / 4);
  // Antialiasing can vary at clipped edges.
  expect(mean, lessThan(meanTolerance));
  expect(fraction, lessThan(changedFractionTolerance));
}
