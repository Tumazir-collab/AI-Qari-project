# Qaida content corrections from the supplied edition

Reference: the 36 embedded images in the user-supplied mistakes.docx, reviewed on 19 September 2026. Its app screenshots show the older transcription. Later explicit user corrections take precedence over this reference. Different published editions must not be mixed to change vowel endings.

Direct visual cross-check: `C:\Users\shzal\OneDrive\Documents\noorani_qaida.pdf` (image-based PDF). The first ten printed takhtis occupy PDF pages 2–19: 1 (p. 2), 2 (pp. 3–5), 3 (p. 6 upper), 4 (p. 6 lower–p. 8 upper), 5 (p. 8 lower–p. 9), 6 (pp. 10–11 upper), 7 (p. 11 lower–p. 12 upper), 8 (p. 12 lower–p. 15 upper), 9 (p. 15 lower–p. 18 upper), and 10 (p. 18 lower–p. 19 upper). The heading halfway down p. 19 starts Takhti 11 and is outside this audit. The printed pages were rendered and inspected as images rather than relying on PDF text extraction.

Takhtis 1, 4, and 10 had no catalog corrections in this pass. Takhtis 2, 3, 5, 6, 7, 8, and 9 are covered by the corrections below. In Takhti 3, all four affected meem clusters preserve both U+0651 shaddah and U+0653 maddah in canonical mark order (`مّٓ`), including `الٓمّٓصٓ`. The Takhti 3 card render was visually rechecked after the change. The bundled Noto Naskh font can differ from the PDF's printed calligraphy in the shape and vertical placement of madd, tanween, and other small signs; exact pixel-for-pixel identity is not guaranteed.

The active curriculum remains Takhtis 1–10, with 716 items. Compared with the previously seeded catalog and the September letter-name correction, 102 entries have corrected display text and/or reading references. Item IDs and overall order are retained. The eight Takhti 9 edits from the earlier online comparison that conflicted with this edition have been reversed.

The Takhti 2 numbered follow-up corrects letter identity, connected forms, and half forms. The latest user corrections set word 14 to `كب` and words 124–126 to `حم`, `لم`, `تمـ`. Word 127 remains `تمت`. Takhti 7 word 30 adds a trailing Tatweel to `هٰٖٗـ`; word 32 is `هٰٖٗ` with no Lām.

The Takhti 9 follow-up uses the user's explicit spellings for words 12, 14, 16, 34, 50, 52, 64, 87, 89, 98, and 101. Words 14, 34, and 101 already matched. Word 8 retains the separately confirmed Kasra under Jeem, Sukūn and Madd on Ya, and following Hamza with Fatha. Words 87 and 89 display a trailing Tatweel, which is stripped only from spoken/audio references. The affected words were rendered together with the bundled font and inspected visually.

A later correction sets Takhti 9 word 4 to `اٖلٰفِ`, word 52 to `تُرٰبًا`, and word 68 to `مَاٰبًا`. These use the supplied Khari Zair/Khari Zabar marks rather than the earlier Hamza or Madd representation.

Additional presentation corrections: Takhti 9 page sizes are 15, 24, 20, 24, 18, so Sharaban and Sawaban remain on page 3. Takhtis 3 and 5 use the bundled Arabic font at regular weight to avoid simulated heavy strokes obscuring small marks. Dammatain remains the semantic Unicode character U+064C, not two duplicated Damma characters. Its exact calligraphic shape is font-dependent. Both printed Haa-Meem groups are retained.

Migration `20260919090000` is present in the authorized hosted database. The 26 September read-only audit found all 716 active practice items across Takhtis 1–10, zero catalog items above 10, zero active later Takhtis, and exact display/reference matches for all 102 corrected rows. Its four replacement function bodies and three Takhti-range constraints matched the local migration. The study-plan constraint is intentionally `NOT VALID` so historical rows can remain. Historical attempts retain their expected-text snapshots; corrections do not retrospectively regrade recordings.

The hosted project originally recorded 13 early migrations under timestamps different from the repository files. All 17 missing repository timestamps were recorded after verifying the live state. Matching no-op local migration files preserve the 13 hosted timestamps without deleting historical records or replaying SQL. Local and hosted migration-version sets now match at 38 entries.

## Corrected catalog entries

The table compares the former seed/letter-name baseline with the corrected content now deployed. It includes earlier verified Takhti 6 corrections and this follow-up pass.

| Takhti | Stable item ID | Previous display | Corrected display |
|---|---|---|---|
| 2 | `takhti_2/takhti2_page_1/r02_c03-0` | جا | لح |
| 2 | `takhti_2/takhti2_page_1/r03_c01-0` | ك | ک |
| 2 | `takhti_2/takhti2_page_1/r03_c02-0` | لك | ك |
| 2 | `takhti_2/takhti2_page_1/r03_c04-0` | لب | كب |
| 2 | `takhti_2/takhti2_page_1/r04_c03-0` | ثلث | تكث |
| 2 | `takhti_2/takhti2_page_1/r07_c03-0` | شس | ثس |
| 2 | `takhti_2/takhti2_page_1/r07_c05-0` | تج | تح |
| 2 | `takhti_2/takhti2_page_2/r01_c01-0` | خن | نخ |
| 2 | `takhti_2/takhti2_page_2/r02_c05-0` | لى | يى |
| 2 | `takhti_2/takhti2_page_2/r04_c03-0` | ثشل | ثثل |
| 2 | `takhti_2/takhti2_page_2/r05_c03-0` | ثشن | ثثن |
| 2 | `takhti_2/takhti2_page_2/r07_c05-0` | بلة | بة |
| 2 | `takhti_2/takhti2_page_2/r08_c03-0` | نہ | نته |
| 2 | `takhti_2/takhti2_page_2/r09_c02-0` | ہم | بہم |
| 2 | `takhti_2/takhti2_page_2/r10_c01-0` | خن | خذ |
| 2 | `takhti_2/takhti2_page_2/r10_c02-0` | را | ر |
| 2 | `takhti_2/takhti2_page_2/r10_c04-0` | جا | جر |
| 2 | `takhti_2/takhti2_page_3/r04_c04-0` | ع | ء |
| 2 | `takhti_2/takhti2_page_3/r05_c01-0` | غز | غر |
| 2 | `takhti_2/takhti2_page_3/r05_c05-0` | تغن | تغذ |
| 2 | `takhti_2/takhti2_page_3/r08_c03-0` | م | مـ |
| 2 | `takhti_2/takhti2_page_3/r09_c01-0` | تمو | تمـ |
| 2 | `takhti_2/takhti2_page_3/r09_c03-0` | تبت | تمت |
| 3 | `takhti_3/takhti3_page_1/r01_c01-0` | الٓمّٰ | الٓمّٓ |
| 3 | `takhti_3/takhti3_page_1/r01_c02-0` | الٓمّٰصٓ | الٓمّٓصٓ |
| 3 | `takhti_3/takhti3_page_1/r01_c04-0` | الٓمّٰرٰ | الٓمّٓرٰ |
| 3 | `takhti_3/takhti3_page_1/r02_c01-0` | كٓهٰيعٓصٓ | كٓهٰيٰعٓصٓ |
| 3 | `takhti_3/takhti3_page_1/r02_c03-0` | طٰسٓمّٰ | طٰسٓمّٓ |
| 3 | `takhti_3/takhti3_page_1/r04_c02-0` | عٓسّقٓ | عٓسٓقٓ |
| 5 | `takhti_5/takhti5_page_1/item_31-0` | تًہ | ةً |
| 6 | `takhti_6/takhti6_page_1/r01_c01-0` | أَبَدًا | اَبَدًا |
| 6 | `takhti_6/takhti6_page_1/r01_c02-0` | أَحَدٌ | اَحَدٌ |
| 6 | `takhti_6/takhti6_page_1/r01_c03-0` | أَخَذَ | اَخَذَ |
| 6 | `takhti_6/takhti6_page_1/r01_c04-0` | أَذِنَ | اَذِنَ |
| 6 | `takhti_6/takhti6_page_1/r01_c05-0` | أَمَرَ | اَمَرَ |
| 6 | `takhti_6/takhti6_page_1/r01_c06-0` | أَنَا | اَنَا |
| 6 | `takhti_6/takhti6_page_1/r02_c09-0` | سُرُرٍ | سُرُرٌ |
| 6 | `takhti_6/takhti6_page_1/r02_c10-0` | سُفْرَةٍ | سَفَرَةٍ |
| 6 | `takhti_6/takhti6_page_1/r03_c02-0` | وُسْطَى | وَسَطًا |
| 6 | `takhti_6/takhti6_page_1/r03_c09-0` | عَمِيَ | عَمَدٍ |
| 6 | `takhti_6/takhti6_page_2/r01_c03-0` | قُدْرَةٌ | قَتَرَةٌ |
| 6 | `takhti_6/takhti6_page_2/r01_c07-0` | قَسَمَ | قَسَمٌ |
| 6 | `takhti_6/takhti6_page_2/r03_c01-0` | فَجَرَةٍ | نَخِرَةً |
| 7 | `t7_p1_r1_i3-0` | سٰٖٗ | رٰٖٗ |
| 7 | `t7_p1_r3_i2-0` | خٰٖٗ | ءٰٖٗ |
| 7 | `t7_p1_r5_i1-0` | حٰٖٗ | خٰٖٗ |
| 7 | `t7_p2_r1_i1-0` | رٰٖٗ | زٰٖٗ |
| 7 | `t7_p2_r4_i3-0` | هٰٖٗ | هٰٖٗـ |
| 7 | `t7_p2_r5_i2-0` | لاٰٖٗ | هٰٖٗ |
| 8 | `t8_p1_item_002-0` | بُوۡ | بُوۡا |
| 8 | `t8_p1_item_005-0` | تُوۡ | تُوۡا |
| 8 | `t8_p1_item_008-0` | ثُوۡ | ثُوۡا |
| 8 | `t8_p1_item_011-0` | حُوۡ | حُوۡا |
| 8 | `t8_p1_item_014-0` | خُوۡ | خُوۡا |
| 8 | `t8_p1_item_017-0` | رُوۡ | رُوۡا |
| 8 | `t8_p1_item_020-0` | زُوۡ | زُوۡا |
| 8 | `t8_p1_item_023-0` | طُوۡ | طُوۡا |
| 8 | `t8_p1_item_026-0` | ظُوۡ | ظُوۡا |
| 8 | `t8_p2_item_002-0` | فُوۡ | فُوۡا |
| 8 | `t8_p2_item_005-0` | هُوۡ | هُوۡا |
| 8 | `t8_p2_item_008-0` | یُوۡ | یُوۡا |
| 8 | `t8_p2_item_010-0` | عَا | ءَا |
| 8 | `t8_p2_item_011-0` | اَوۡ | اُوۡا |
| 8 | `t8_p2_item_014-0` | جُوۡ | جُوۡا |
| 8 | `t8_p2_item_017-0` | دُوۡ | دُوۡا |
| 8 | `t8_p2_item_020-0` | ذُوۡ | ذُوۡا |
| 8 | `t8_p2_item_023-0` | سُوۡ | سُوۡا |
| 8 | `t8_p2_item_026-0` | شُوۡ | شُوۡا |
| 8 | `t8_p2_item_029-0` | صُوۡ | صُوۡا |
| 8 | `t8_p3_item_002-0` | ضُوۡ | ضُوۡا |
| 8 | `t8_p3_item_005-0` | عُوۡ | عُوۡا |
| 8 | `t8_p3_item_008-0` | غُوۡ | غُوۡا |
| 8 | `t8_p3_item_011-0` | قُوۡ | قُوۡا |
| 8 | `t8_p3_item_013-0` | گَا | كَا |
| 8 | `t8_p3_item_014-0` | گُوۡ | كُوۡا |
| 8 | `t8_p3_item_015-0` | گِیۡ | كِیۡ |
| 8 | `t8_p3_item_017-0` | لُوۡ | لُوۡا |
| 8 | `t8_p3_item_020-0` | مُوۡ | مُوۡا |
| 8 | `t8_p3_item_023-0` | نُوۡ | نُوۡا |
| 8 | `t8_p3_item_026-0` | وُوۡ | وُوۡا |
| 8 | `t8_p2_item_047-0` | گَوۡ | كَوۡ |
| 8 | `t8_p2_item_048-0` | گَیۡ | كَیۡ |
| 9 | `t9_item_004-0` | إِلٰفِ | اٖلٰفِ |
| 9 | `t9_item_005-0` | أَيْنَ | اَيْنَ |
| 9 | `t9_item_008-0` | جَآءِيًّا | جِایْٓءَ |
| 9 | `t9_item_012-0` | دَاوٗدُ | دٰوٗدُ |
| 9 | `t9_item_014-0` | رَضَوْا | رَضُوْا |
| 9 | `t9_item_016-0` | مَلَكٍ | مٰلِكِ |
| 9 | `t9_item_034-0` | مَآءً | مَآءٍ |
| 9 | `t9_item_047-0` | أَعُوْذُ | اَعُوْذُ |
| 9 | `t9_item_048-0` | أَكِيْدُ | اَكِيْدُ |
| 9 | `t9_item_050-0` | يَدَهُ | يَدٰهُ |
| 9 | `t9_item_052-0` | تُرَابًا | تُرٰبًا |
| 9 | `t9_item_064-0` | كُتُبًا | كِتٰبًا |
| 9 | `t9_item_068-0` | مَاَبًا | مَاٰبًا |
| 9 | `t9_item_075-0` | وَفَاقًا | وِفَاقًا |
| 9 | `t9_item_081-0` | أَثِيْمٍ | اَثِيْمٍ |
| 9 | `t9_item_082-0` | أَلِيْمٍ | اَلِيْمٍ |
| 9 | `t9_item_087-0` | عَظِيْمٌ | عَظِيْمٍـ |
| 9 | `t9_item_089-0` | كَرِيْمٍ | كَرِيْمٍـ |
| 9 | `t9_item_097-0` | عَيْشَةٍ | عِيْشَةٍ |
| 9 | `t9_item_098-0` | مَوْءُۥدَةٌ | مَوْءُدَةٌ |

## Verification

Run `flutter test` and `flutter analyze`. Run `flutter test tool/export_qaida_content_fix_test.dart` to reproduce the correction inventory. Screenshot baselines are regenerated only after inspecting the changed Arabic rendering. Passing software checks validates data consistency and rendering, not synthesized Tajweed timing or pronunciation accuracy.
