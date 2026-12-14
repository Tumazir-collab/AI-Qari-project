// flutter build apk --profile --target-platform android-x64 -t tool/tasbih_render_smoke.dart
import 'dart:async';
import 'dart:convert';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/tasbih_tree.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    home: const _TreeRenderSmoke(),
  ),
);

class _TreeRenderSmoke extends StatefulWidget {
  const _TreeRenderSmoke();
  @override
  State<_TreeRenderSmoke> createState() => _TreeRenderSmokeState();
}

class _TreeRenderSmokeState extends State<_TreeRenderSmoke> {
  final _frames = <FrameTiming>[];
  int _count = 1000;
  bool _cached = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run()));
  }

  Future<void> _run() async {
    for (final (start, cached) in [(1000, true), (100, true), (100, false)]) {
      if (!mounted) return;
      setState(() {
        _count = start;
        _cached = cached;
      });
      await _measure(start, cached);
    }
  }

  Future<void> _measure(int start, bool cached) async {
    void collect(List<FrameTiming> frames) => _frames.addAll(frames);
    try {
      if (!kProfileMode) throw StateError('Run this harness in profile mode.');
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      _frames.clear();
      SchedulerBinding.instance.addTimingsCallback(collect);
      for (var i = 0; i < 30; i++) {
        if (!mounted) return;
        setState(() => _count++);
        await Future<void>.delayed(const Duration(milliseconds: 320));
      }
      await Future<void>.delayed(const Duration(seconds: 1));
      if (_frames.length < 10) {
        throw StateError('Expected at least 10 timed frames.');
      }
      double p95(Duration Function(FrameTiming) duration) {
        final values =
            _frames.map((frame) => duration(frame).inMicroseconds).toList()
              ..sort();
        return double.parse(
          (values[(values.length * .95).ceil() - 1] / 1000).toStringAsFixed(3),
        );
      }

      debugPrint(
        'TREE_RENDER_SMOKE ${jsonEncode({'status': 'pass', 'start_count': start, 'cached': cached, 'count': _count, 'increments': 30, 'frames': _frames.length, 'build_p95_ms': p95((frame) => frame.buildDuration), 'raster_p95_ms': p95((frame) => frame.rasterDuration)})}',
      );
    } catch (error) {
      debugPrint(
        'TREE_RENDER_SMOKE ${jsonEncode({'status': 'fail', 'count': _count, 'frames': _frames.length, 'error': '$error'})}',
      );
    } finally {
      SchedulerBinding.instance.removeTimingsCallback(collect);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SizedBox(
        width: 340,
        height: 400,
        child: TasbihTree(
          count: _count,
          target: 10000,
          onTap: () {},
          debugUseBitmapCache: _cached,
        ),
      ),
    ),
  );
}
