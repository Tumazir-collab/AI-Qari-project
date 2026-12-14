import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'all FLAC assets retain the verified original PCM format and archive identity',
    () {
      final report =
          jsonDecode(
                File(
                  'docs/evidence/reference-audio-lossless.json',
                ).readAsStringSync(),
              )
              as Map;
      final clips = report['clips'] as List;
      expect(clips, hasLength(1097));
      expect(report['all_decoded_pcm_identical'], isTrue);
      final seen = <String>{};
      for (final clip in clips.cast<Map>()) {
        final asset = clip['asset'] as String;
        expect(seen.add(asset), isTrue);
        final source = File(clip['source'] as String).readAsBytesSync();
        final bytes = File(asset).readAsBytesSync();
        expect(sha256.convert(source).toString(), clip['source_sha256']);
        expect(sha256.convert(bytes).toString(), clip['asset_sha256']);
        expect(clip['source_pcm_sha256'], clip['decoded_pcm_sha256']);
        expect(String.fromCharCodes(bytes.take(4)), 'fLaC');
        final packed = ByteData.sublistView(bytes).getUint64(18, Endian.big);
        expect(packed >> 44, clip['sample_rate']);
        expect(((packed >> 41) & 7) + 1, clip['channels']);
        expect(((packed >> 36) & 31) + 1, clip['bits_per_sample']);
        expect(packed & ((1 << 36) - 1), clip['frames']);
        expect(clip['sample_rate'], 24000);
        expect(clip['channels'], 1);
        expect(clip['bits_per_sample'], 16);
      }
    },
  );
}
