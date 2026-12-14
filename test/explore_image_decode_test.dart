import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/features/explore/screens/explore_visuals.dart';

// Codec timings measure the test host.
void main() {
  testWidgets('Explore hero decodes enough pixels for its rendered DPR', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const asset = 'assets/explore/explore-quran.png';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExploreHero(
            title: 'Quran',
            subtitle: 'Read and listen.',
            asset: asset,
          ),
        ),
      ),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as ResizeImage).width, 300);
    expect(image.width, 100);
  });

  if (Platform.environment['QARI_PROFILE_IMAGES'] != '1') return;
  testWidgets('measure full decode versus display-sized decode', (
    tester,
  ) async {
    final rows = <Map<String, Object>>[];
    await tester.runAsync(() async {
      for (final name in ['explore-quran', 'explore-beads', 'explore-mosque']) {
        final stem = 'assets/explore/$name';
        final asset = '$stem.png';
        for (final width in [0, 300, 600]) {
          final cache = PaintingBinding.instance.imageCache;
          cache.clear();
          cache.clearLiveImages();
          final ImageProvider provider = width == 0
              ? AssetImage(asset)
              : ResizeImage(AssetImage(asset), width: width);
          final completer = Completer<ImageInfo>();
          final watch = Stopwatch()..start();
          final stream = provider.resolve(ImageConfiguration.empty);
          final listener = ImageStreamListener(
            (info, _) => completer.complete(info),
            onError: (Object error, StackTrace? stack) =>
                completer.completeError(error, stack),
          );
          stream.addListener(listener);
          final info = await completer.future;
          watch.stop();
          stream.removeListener(listener);
          rows.add({
            'asset': asset,
            'requestedWidth': width,
            'decodedWidth': info.image.width,
            'decodedHeight': info.image.height,
            'decodedBytes': info.image.width * info.image.height * 4,
            'imageCacheBytes': cache.currentSizeBytes,
            'decodeMicros': watch.elapsedMicroseconds,
          });
          if (width > 0) expect(info.image.width, width);
          info.dispose();
        }
      }
    });
    final file = File('output/explore-image-decode-profile.json');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(rows));
    // ignore: avoid_print
    print('IMAGE_DECODE_PROFILE:${jsonEncode(rows)}');
  });
}
