import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/shared/index.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Roboto',
    )..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final width in [320.0, 390.0, 740.0, 1024.0]) {
    testWidgets(
      'notched dock exposes every tab and selected semantics at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 210);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var selected = AppMainDestination.home;
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              home: StatefulBuilder(
                builder: (context, setState) => Scaffold(
                  bottomNavigationBar: AppMainNavigationBar(
                    selectedDestination: selected,
                    onDestinationSelected: (value) =>
                        setState(() => selected = value),
                  ),
                ),
              ),
            ),
          ),
        );
        for (final destination in AppMainDestination.home.peers) {
          await tester.tap(find.byKey(ValueKey('nav-${destination.name}')));
          await tester.pumpAndSettle();
          expect(selected, destination);
          expect(
            tester
                .widget<Semantics>(
                  find.byKey(ValueKey('nav-${destination.name}')),
                )
                .properties
                .selected,
            isTrue,
          );
          _expectGravityDock(tester);
          final target = tester.getRect(
            find.byKey(ValueKey('nav-${destination.name}')),
          );
          final ball = tester.getRect(
            find.byKey(const ValueKey('navigation-active-ball')),
          );
          expect(target.width, greaterThanOrEqualTo(48));
          expect(target.center.dx, closeTo(ball.center.dx, .01));
          await tester.tapAt(Offset(ball.center.dx, ball.top + 4));
          await tester.pumpAndSettle();
          expect(selected, destination);
          expect(tester.takeException(), isNull);
          if (width == 390 &&
              Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
            await tester.runAsync(() async {
              final image =
                  await (key.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory(
                '.impeccable/review/explore-v10039/notched-nav',
              )..createSync(recursive: true);
              File(
                '${dir.path}/${destination.name}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        }
      },
    );
  }
  testWidgets(
    'enlarged labels remain inside the shared floating dock on narrow phones',
    (tester) async {
      tester.view.physicalSize = const Size(320, 300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final scale in [1.31, 2.0, 3.5]) {
        AppMainDestination? selected;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: Scaffold(
              bottomNavigationBar: AppMainNavigationBar(
                selectedDestination: AppMainDestination.explore,
                onDestinationSelected: (value) => selected = value,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final destination in AppMainDestination.home.peers) {
          final label = find.text(destination.label);
          final paragraph = tester.renderObject<RenderParagraph>(label);
          expect(paragraph.didExceedMaxLines, isFalse);
          expect(paragraph.textScaler.scale(12), closeTo(12 * scale, .01));
          await tester.ensureVisible(label);
          await tester.pumpAndSettle();
          await tester.tap(label);
          await tester.pump();
          expect(selected, destination);
        }
        expect(find.byType(FloatingNotchedNavigationBar), findsOneWidget);
        expect(
          find.byKey(const ValueKey('navigation-accessible-scroll')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
  testWidgets('large text and reduced motion keep child tabs usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final scale in [1.0, 1.3, 2.0]) {
      AppMainDestination? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(
            bottomNavigationBar: AppMainNavigationBar(
              selectedDestination: AppMainDestination.learn,
              onDestinationSelected: (value) => selected = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Achievements'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Achievements'));
      await tester.pump();
      expect(selected, AppMainDestination.stars);
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets(
    'large-text navigation keeps selected Explore and Settings visible',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final selected = ValueNotifier(AppMainDestination.explore);
      addTearDown(selected.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: ValueListenableBuilder(
            valueListenable: selected,
            builder: (context, value, _) => Scaffold(
              bottomNavigationBar: AppMainNavigationBar(
                selectedDestination: value,
                onDestinationSelected: (value) => selected.value = value,
              ),
            ),
          ),
        ),
      );
      for (final value in [
        AppMainDestination.explore,
        AppMainDestination.settings,
        AppMainDestination.home,
      ]) {
        selected.value = value;
        await tester.pumpAndSettle();
        final bounds = tester.getRect(find.text(value.label));
        expect(bounds.left, greaterThanOrEqualTo(0));
        expect(bounds.right, lessThanOrEqualTo(320));
        expect(find.text(value.label).hitTestable(), findsOneWidget);
        final viewport = tester.getRect(
          find.byKey(const ValueKey('navigation-accessible-scroll')),
        );
        void checkTiles() {
          for (final destination in value.peers) {
            final tile = tester.getRect(
              find.byKey(ValueKey('nav-${destination.name}')),
            );
            if (tile.right <= viewport.left + .1 ||
                tile.left >= viewport.right - .1) {
              continue;
            }
            expect(tile.left, greaterThanOrEqualTo(viewport.left - .1));
            expect(tile.right, lessThanOrEqualTo(viewport.right + .1));
          }
        }

        checkTiles();
        await tester.drag(
          find.byKey(const ValueKey('navigation-accessible-scroll')),
          const Offset(-160, 0),
        );
        await tester.pumpAndSettle();
        checkTiles();
      }
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'large-text selected tab reveals after an initially covered route returns',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => const SizedBox()),
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                bottomNavigationBar: AppMainNavigationBar(
                  selectedDestination: AppMainDestination.settings,
                  onDestinationSelected: (_) {},
                ),
              ),
            ),
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Covered route')),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      final bounds = tester.getRect(find.text('Settings'));
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(320));
      expect(find.text('Settings').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'edge-to-edge animation keeps the gravity curve safe in both directions',
    (tester) async {
      tester.view.physicalSize = const Size(320, 210);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final direction in TextDirection.values) {
        var selected = AppMainDestination.home;
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: StatefulBuilder(
                builder: (context, setState) => Scaffold(
                  bottomNavigationBar: AppMainNavigationBar(
                    selectedDestination: selected,
                    onDestinationSelected: (value) =>
                        setState(() => selected = value),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final destination in [
          AppMainDestination.settings,
          AppMainDestination.home,
        ]) {
          await tester.tap(find.byKey(ValueKey('nav-${destination.name}')));
          await tester.pump();
          for (var frame = 0; frame < 5; frame++) {
            await tester.pump(const Duration(milliseconds: 75));
            _expectGravityDock(tester);
          }
          await tester.pumpAndSettle();
          final slot = tester.getRect(
            find.byKey(ValueKey('nav-${destination.name}')),
          );
          final ball = tester.getRect(
            find.byKey(const ValueKey('navigation-active-ball')),
          );
          expect(slot.center.dx, closeTo(ball.center.dx, .01));
        }
        expect(tester.takeException(), isNull);
      }
    },
  );
}

void _expectGravityDock(WidgetTester tester) {
  final dockFinder = find.byKey(const ValueKey('navigation-dock'));
  final dock = tester.widget<PhysicalShape>(dockFinder);
  final dockBounds = tester.getRect(dockFinder);
  final ball = tester.getRect(
    find.byKey(const ValueKey('navigation-active-ball')),
  );
  expect(ball.left, greaterThanOrEqualTo(dockBounds.left));
  expect(ball.right, lessThanOrEqualTo(dockBounds.right));
  final path = dock.clipper.getClip(dockBounds.size);
  expect(path.getBounds(), Offset.zero & dockBounds.size);
  final center = ball.center - dockBounds.topLeft;
  for (var step = 0; step <= 12; step++) {
    final angle = math.pi * step / 12;
    final radial = Offset(math.cos(angle), math.sin(angle));
    expect(path.contains(center + radial * 29), isFalse);
    final outer = center + radial * 44;
    if (outer.dx >= 10 && outer.dx <= dockBounds.width - 10) {
      expect(path.contains(outer), isTrue);
    }
  }
  expect(path.contains(Offset(center.dx, 33)), isFalse);
  expect(path.contains(Offset(center.dx, 35)), isTrue);
  for (final dx in [-.5, .5]) {
    expect(path.contains(Offset(center.dx + dx, 33.9)), isFalse);
    expect(path.contains(Offset(center.dx + dx, 34.1)), isTrue);
  }
}
