import 'dart:convert';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_8/takhti_8_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_9/takhti_9_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_10/takhti_10_content.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_curriculum.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

List<Object> _catalog(int number) => [
  for (final page in catalogTakhtiPages(number))
    [
      page.id,
      page.pageNumber,
      for (final row in page.rows)
        [
          row.rowNumber,
          for (final c in row.cells)
            [
              c.id,
              c.pageId,
              c.row,
              c.rtlColumn,
              c.audioKey,
              c.mainArabicDisplay,
              c.displayMode.name,
              c.tanweenColorGroup?.name,
              c.needsManualConfirmation,
              c.normalizedRect.left,
              c.normalizedRect.top,
              c.normalizedRect.right,
              c.normalizedRect.bottom,
              [
                for (final g in c.helperGlyphs)
                  [g.text, g.colorGroup.name, g.role.name],
              ],
              [
                for (final a in c.semanticColorData)
                  [a.colorGroup.name, a.weight],
              ],
              catalogReferenceAudioAsset(number, c.id),
            ],
        ],
    ],
  for (final i in catalogLessonItems(number))
    [
      i.id,
      i.takhtiNumber,
      i.itemOrder,
      i.itemType.name,
      i.arabicText,
      i.hurufColorGroup.name,
      i.transliteration,
      i.instruction,
      i.hintText,
      i.isActive,
      i.readAsUnit,
    ],
  for (final i in catalogPracticeItems(number))
    [
      i.id,
      i.lessonId,
      i.orderIndex,
      i.arabicText,
      i.transliteration,
      i.status.name,
      i.displayLabel,
      i.spokenReference,
      i.referenceAudioText,
    ],
  if (number == 8) ...[
    for (final i in takhtiEightPartOneItems)
      [
        i.id,
        i.assessmentArabic,
        i.originalReferenceRow,
        i.originalRtlPosition,
        i.order,
      ],
    for (final i in takhtiEightPartTwoItems)
      [
        i.id,
        i.assessmentArabic,
        i.originalReferenceRow,
        i.originalRtlPosition,
        i.order,
      ],
  ],
  if (number == 9)
    for (final i in takhtiNineItems)
      [
        i.id,
        i.originalReferenceSection,
        i.originalReferenceRow,
        i.originalRtlPosition,
        i.order,
      ],
  if (number == 10)
    for (final i in takhtiTenItems)
      [
        i.id,
        i.originalReferenceSection,
        i.originalReferenceRow,
        i.originalRtlPosition,
        i.order,
      ],
];

// Fingerprints of the published lessons before consolidating the page builders.
// When the curriculum changes, review the affected entries against the source.
const _expected = {
  1: 'cb37d7fe24e9daf636d98208a05a0cc9dc61e551d3c099ebc10996442ee9a046',
  2: 'd3a55719468d11794ce72929899e758b5955a01857b0ba6c74ab702f79f0135a',
  3: '820b58e8dd8c17c6cb0d3139ebbfa7e4029fccfd40dd98402483c2e8295b89e6',
  4: '17ba1f94628493cb027877dff907d73acdca9c9712f830a2ef415b8b2a6a437c',
  5: '74f891ad94a42b057b90ffa9798f6c445501f47e92dfb07a0f4f9f31e02a0cf5',
  6: '72181f2e54ae0f726cebed561450ebe85765fef84403b535fd293022d643c339',
  7: '030b9fe1bac86c0927d2515cee6a936f5d9bd674d819a7edaf2644cacd6c1fc3',
  8: '6128f36bd796bc06a0de4064f87183cdc8c1ba8834669e5f5027536d89b24af3',
  9: '1496980c672065ec59f1155ee9c2b4565888ff55d4e122c7fa9dc546ee317929',
  10: '15ef5cb00ffb518235af96991743a3b9d038ddb34c056ce2c58b89a77db9e820',
  11: '9f320c55f46a857ecc0c775f4b49548130a6004172bbd788a821d29aefc3cdd2',
  12: '3f6a20467abad7ab9af389249148e30d601bec3bc80cc8ff3a97ed90631e699a',
  13: '13e3e103ab1d0d0b8c576824e254068475533ab94a8ff10246b7974fb501b4f5',
  14: '6f1420f5f01a0be4fd9fa8f5eee16c2ec197c30e7a548209ea779b3c6d91030c',
  15: '123444e8623dfc91921416a4d3c0eee93fbf8a1d2f64d397c5ff555814a98668',
  16: '3d18b4662c9bafa27fbc47420e5f1c8a7bcc8659b1887214cbfcc6fd4a0225e7',
};

void main() {
  for (var n = 1; n <= maxCatalogTakhti; n++) {
    test('Takhti $n published catalog', () {
      final digest = sha256.convert(utf8.encode(jsonEncode(_catalog(n))));
      expect(digest.toString(), _expected[n]);
    });
  }
}
