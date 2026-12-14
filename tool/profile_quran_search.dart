import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ai_qari_project/features/explore/screens/quran_screen.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';

/// Run with flutter run --profile -t tool/profile_quran_search.dart.
/// Each fresh screen starts without a search index. The catalog is already open.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final catalog = await ExploreCatalog.load();
  for (var visit = 1; visit <= 8; visit++) {
    runApp(
      ProviderScope(
        child: MaterialApp(
          home: QuranScreen(key: UniqueKey(), catalog: catalog),
        ),
      ),
    );
    await binding.endOfFrame;
    for (final (query, count) in [
      ('mercy', 144),
      ('الرحمن', 48),
      ('2:255', 1),
    ]) {
      final field = _find<TextField>((_) => true)!;
      final elapsed = Stopwatch()..start();
      field.controller!.text = query;
      field.onChanged!(query);
      do {
        await Future<void>.delayed(const Duration(milliseconds: 8));
        await binding.endOfFrame;
        if (_find<Text>((text) => text.data == '$count results') != null) break;
        if (elapsed.elapsed > const Duration(seconds: 5)) {
          throw StateError('Missing result count for $query');
        }
      } while (true);
      debugPrint(
        'visit=$visit query=$query results=$count ms=${elapsed.elapsedMilliseconds}',
      );
    }
  }
}

T? _find<T extends Widget>(bool Function(T) matches) {
  T? found;
  void visit(Element element) {
    final widget = element.widget;
    if (widget is T && matches(widget)) {
      found = widget;
    } else if (found == null) {
      element.visitChildren(visit);
    }
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}
