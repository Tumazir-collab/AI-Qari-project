import 'dart:convert';

import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'background catalog parsing retries failure and shares complete content',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        final source = switch (path) {
          'assets/explore/quran.json' => '{"surahs":[]}',
          'assets/explore/devotions.json' => '{"chapters":[],"daily":[]}',
          'assets/explore/urdu_meanings.json' => '{}',
          _ => throw StateError('Unexpected asset $path'),
        };
        return ByteData.sublistView(Uint8List.fromList(utf8.encode(source)));
      });
      addTearDown(() {
        messenger.setMockMessageHandler('flutter/assets', null);
      });

      await expectLater(ExploreCatalog.load(), throwsFormatException);
      messenger.setMockMessageHandler('flutter/assets', null);

      final first = ExploreCatalog.load();
      final concurrent = ExploreCatalog.load();
      expect(identical(first, concurrent), isTrue);
      final catalog = await first;
      expect(catalog.surahs, hasLength(114));
      expect(
        catalog.surahs.fold<int>(
          0,
          (total, surah) => total + (surah['ayahs'] as List).length,
        ),
        6236,
      );
      expect(catalog.juz, hasLength(30));
      expect(catalog.chapters, isNotEmpty);
      expect(catalog.daily, isNotEmpty);
      expect(catalog.urdu, isNotEmpty);
      expect(catalog.editions, isNotEmpty);
      expect(identical(ExploreCatalog.load(), first), isTrue);
      expect(identical(await concurrent, catalog), isTrue);
    },
  );
}
