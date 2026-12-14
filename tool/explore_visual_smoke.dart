import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/devotions_screen.dart';
import 'package:ai_qari_project/features/explore/screens/prayer_screens.dart';
import 'package:ai_qari_project/features/explore/screens/quran_screen.dart';
import 'package:ai_qari_project/features/explore/screens/tasbih_tree.dart';
import 'package:ai_qari_project/features/explore/services/explore_audio.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:ai_qari_project/features/explore/services/prayer_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final catalog = await ExploreCatalog.load();
  final store = ExploreStore(parentId: null);
  await store.ready;
  await store.change('preferences', 'reader', {'language': 'en'});
  await store.change('preferences', 'tasbih', {
    'haptic': false,
    'target': 10000,
    'session': 'visual-emulator',
    'label': 'SubhanAllah',
  });
  await store.change('counter', 'visual-emulator', {
    'count': 10000,
    'target': 10000,
    'label': 'SubhanAllah',
  });
  await PrayerService.save(PrayerSettings(configured: true));
  final key = GlobalKey<_VisualHarnessState>();
  runApp(
    ProviderScope(
      overrides: [exploreStoreProvider.overrideWithValue(store)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: _VisualHarness(key: key, catalog: catalog),
      ),
    ),
  );
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 8766);
  debugPrint('EXPLORE_VISUAL_READY');
  await for (final request in server) {
    try {
      final action = request.uri.path;
      final query = request.uri.queryParameters;
      Map<String, double>? target;
      if (action == '/page') {
        if (query['name'] == 'tasbih') {
          await store.change('counter', 'visual-emulator', {
            'count': int.tryParse(query['count'] ?? '') ?? 10000,
            'target': 10000,
            'label': 'SubhanAllah',
          });
        }
        key.currentState!.show(query['name'] ?? 'reader');
      } else if (action == '/scroll') {
        final scroll = _scroll();
        final offset =
            double.tryParse(query['offset'] ?? '') ?? scroll.position.pixels;
        scroll.position.jumpTo(
          offset.clamp(0, scroll.position.maxScrollExtent),
        );
      } else if (action == '/reveal') {
        final element = _find(
          (element) =>
              query['tooltip'] != null &&
                  element.widget is IconButton &&
                  (element.widget as IconButton).tooltip == query['tooltip'] ||
              query['text'] != null &&
                  element.widget is Text &&
                  (element.widget as Text).data == query['text'] ||
              query['key'] != null &&
                  element.widget.key == ValueKey<String>(query['key']!),
        );
        if (element == null) {
          throw StateError('The requested control is not built yet.');
        }
        await Scrollable.ensureVisible(
          element,
          alignment: .15,
          duration: const Duration(milliseconds: 250),
        );
      } else if (action == '/stop') {
        await ExploreAudio.available.value?.stop();
      } else if (action == '/target') {
        final tooltip = query['tooltip'],
            text = query['text'],
            key = query['key'];
        final element =
            _find(
              (element) =>
                  tooltip != null &&
                      element.widget is IconButton &&
                      (element.widget as IconButton).tooltip == tooltip ||
                  text != null &&
                      element.widget is ButtonStyleButton &&
                      _hasText(element, text) ||
                  key != null && element.widget.key == ValueKey(key),
            ) ??
            _find(
              (element) =>
                  text != null &&
                  element.widget is ListTile &&
                  (element.widget as ListTile).title is Text &&
                  ((element.widget as ListTile).title as Text).data!.startsWith(
                    text,
                  ),
            );
        if (element == null) throw StateError('Control not found.');
        final box = element.findRenderObject() as RenderBox;
        final point = box.localToGlobal(box.size.center(Offset.zero));
        target = {
          'x': point.dx,
          'y': point.dy,
          'width': box.size.width,
          'height': box.size.height,
        };
      } else if (action == '/tap') {
        final tooltip = query['tooltip'];
        final text = query['text'];
        final button = _find(
          (element) =>
              tooltip != null &&
                  element.widget is IconButton &&
                  (element.widget as IconButton).tooltip == tooltip ||
              text != null &&
                  element.widget is ButtonStyleButton &&
                  _hasText(element, text),
        );
        if (button?.widget case final IconButton control) {
          if (control.onPressed == null) {
            throw StateError('Control is disabled.');
          }
          control.onPressed!();
        } else if (button?.widget case final ButtonStyleButton control) {
          if (control.onPressed == null) {
            throw StateError('Control is disabled.');
          }
          control.onPressed!();
        } else {
          final tile = _find(
            (element) =>
                element.widget is ListTile &&
                (element.widget as ListTile).title is Text &&
                ((element.widget as ListTile).title as Text).data!.startsWith(
                  text ?? '\u0000',
                ),
          );
          if (tile?.widget case final ListTile control) {
            control.onTap?.call();
          } else {
            throw StateError('Control not found.');
          }
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
      final audio = ExploreAudio.available.value;
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      ScrollableState? scroll;
      try {
        scroll = _scroll();
      } catch (_) {}
      final treePaint = _find(
        (element) =>
            element.widget is CustomPaint &&
            element.findAncestorWidgetOfExactType<TasbihTree>() != null,
      );
      final dynamic treePainter = (treePaint?.widget as CustomPaint?)?.painter;
      final treeBox = treePaint?.findRenderObject() as RenderBox?;
      final treeOrigin = treeBox?.localToGlobal(Offset.zero);
      final selectedActions = <String, bool>{};
      _find((element) {
        if (element.widget case final IconButton button) {
          if (button.key case ValueKey<String>(
            value: final value,
          ) when value.startsWith('ayah-play-')) {
            selectedActions[value] = button.isSelected == true;
          }
        }
        return false;
      });
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'ok': true,
          'target': target,
          'ratio': view.devicePixelRatio,
          'counter': store.value('counter', 'visual-emulator')['count'],
          'page': key.currentState!.page,
          'width': view.physicalSize.width / view.devicePixelRatio,
          'height': view.physicalSize.height / view.devicePixelRatio,
          'scroll': scroll?.position.pixels,
          'maxScroll': scroll?.position.maxScrollExtent,
          'viewport': scroll?.position.viewportDimension,
          'selectedAyahActions': selectedActions,
          'tree': treePaint == null
              ? null
              : {
                  'cachedCount': treePainter.cachedCount,
                  'cachedPixelRatio': treePainter.cachedPixelRatio,
                  'width': treeBox?.size.width,
                  'height': treeBox?.size.height,
                  'left': treeOrigin?.dx,
                  'top': treeOrigin?.dy,
                },
          'audio': {
            'id': audio?.mediaItem.value?.id,
            'position':
                audio?.playbackState.value.updatePosition.inMilliseconds,
            'duration': audio?.mediaItem.value?.duration?.inMilliseconds,
            'playing': audio?.playbackState.value.playing,
            'repeat': audio?.playbackState.value.repeatMode.name,
            'continuous': audio?.autoAdvance,
            'error': audio?.error,
          },
        }),
      );
    } catch (error) {
      request.response.statusCode = 400;
      request.response.write(jsonEncode({'ok': false, 'error': '$error'}));
    } finally {
      await request.response.close();
    }
  }
}

class _VisualHarness extends StatefulWidget {
  const _VisualHarness({required this.catalog, super.key});
  final ExploreCatalog catalog;
  @override
  State<_VisualHarness> createState() => _VisualHarnessState();
}

class _VisualHarnessState extends State<_VisualHarness> {
  String page = 'reader';
  void show(String value) => setState(() => page = value);
  Widget _page() => switch (page) {
    'tasbih' => const TasbihScreen(),
    'prayer' => PrayerSettingsScreen(
      settings: PrayerSettings(configured: true),
    ),
    'qibla' => const QiblaScreen(),
    'dua' => DuaScreen(
      catalog: widget.catalog,
      item: {...widget.catalog.items(1).first, 'title': 'Waking up'},
    ),
    _ => QuranReader(catalog: widget.catalog, surahId: 1),
  };
  @override
  Widget build(BuildContext context) => Navigator(
    key: ValueKey(page),
    onGenerateInitialRoutes: (_, _) => [
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      MaterialPageRoute<void>(builder: (_) => _page()),
    ],
    onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => _page()),
  );
}

Element? _find(bool Function(Element) matches) {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    if (matches(element)) {
      found = element;
      return;
    }
    element.visitChildren(visit);
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  return found;
}

bool _hasText(Element element, String text) {
  var found = false;
  void visit(Element child) {
    if (child.widget case Text(data: final String data)) {
      if (data == text) found = true;
    }
    if (!found) child.visitChildren(visit);
  }

  visit(element);
  return found;
}

ScrollableState _scroll() {
  final element = _find(
    (element) =>
        element is StatefulElement &&
        element.state is ScrollableState &&
        element.findAncestorWidgetOfExactType<NavigationRail>() == null,
  );
  if (element == null) throw StateError('No page scroll viewport.');
  return (element as StatefulElement).state as ScrollableState;
}
