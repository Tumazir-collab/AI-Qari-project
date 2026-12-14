import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest =
      jsonDecode(
            File(
              'docs/evidence/lossless-image-conversion.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  for (final row in (manifest['images'] as List).cast<Map<String, dynamic>>()) {
    test('Flutter decodes ${row['output']} without changing a pixel', () async {
      final assetManifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      expect(assetManifest.listAssets(), contains(row['output']));
      expect(assetManifest.listAssets(), isNot(contains(row['source'])));
      final png = await File(row['source'] as String).readAsBytes();
      final webp = await rootBundle.load(row['output'] as String);
      final codecs = [
        await ui.instantiateImageCodec(png),
        await ui.instantiateImageCodec(
          webp.buffer.asUint8List(webp.offsetInBytes, webp.lengthInBytes),
        ),
      ];
      final frames = [
        await codecs[0].getNextFrame(),
        await codecs[1].getNextFrame(),
      ];
      try {
        final hashes = <String>[];
        for (final frame in frames) {
          expect(frame.image.width, row['width']);
          expect(frame.image.height, row['height']);
          final pixels = (await frame.image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          hashes.add(
            sha256
                .convert(
                  pixels.buffer.asUint8List(
                    pixels.offsetInBytes,
                    pixels.lengthInBytes,
                  ),
                )
                .toString(),
          );
        }
        expect(
          hashes[0],
          hashes[1],
          reason: 'Every decoded RGBA byte must match',
        );
      } finally {
        for (final frame in frames) {
          frame.image.dispose();
        }
        for (final codec in codecs) {
          codec.dispose();
        }
      }
    });
  }
}
