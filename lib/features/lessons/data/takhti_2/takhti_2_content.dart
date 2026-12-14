import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/qaida_lesson_item.dart';
import '../../models/takhti_page.dart';
import '../lesson_grid.dart';

final takhtiTwoPages = <TakhtiPage>[
  lessonGrid(
    takhti: 2,
    page: 1,
    columns: 5,
    gridLeft: 0.075,
    gridWidth: 0.85,
    gridTop: 0.385,
    gridBottom: 0.94,
    rows: const [
      [
        GridEntry('ا', [b]),
        GridEntry('لا', [r, p], confirm: true),
        GridEntry('لا', [b, p], confirm: true),
        GridEntry('با', [b, p], confirm: true),
        GridEntry('لا', [p, dr], confirm: true),
      ],
      [
        GridEntry('ل', [p], confirm: true),
        GridEntry('لا', [p, dr], confirm: true),
        GridEntry('لح', [dr, b], confirm: true),
        GridEntry('لا', [b, dr], confirm: true),
        GridEntry('بلب', [r, p, b], confirm: true),
      ],
      [
        GridEntry('ک', [b], confirm: true),
        GridEntry('ك', [r], confirm: true),
        GridEntry('كب', [b, p], confirm: true),
        GridEntry('كب', [dr, b], confirm: true),
        GridEntry('كا', [r, b], confirm: true),
      ],
      [
        GridEntry('كا', [p, b], confirm: true),
        GridEntry('بكت', [b, b, b], confirm: true),
        GridEntry('تكث', [r, b, p], confirm: true),
        GridEntry('ب', [b]),
        GridEntry('ت', [dr]),
      ],
      [
        GridEntry('ث', [dr]),
        GridEntry('ن', [b]),
        GridEntry('ی', [p]),
        GridEntry('با', [dr, b], confirm: true),
        GridEntry('نا', [b, dr], confirm: true),
      ],
      [
        GridEntry('تا', [p, p], confirm: true),
        GridEntry('یا', [dr, p], confirm: true),
        GridEntry('ثا', [dr, b], confirm: true),
        GridEntry('بس', [p, b], confirm: true),
        GridEntry('یس', [p, b], confirm: true),
      ],
      [
        GridEntry('نس', [dr, b], confirm: true),
        GridEntry('تس', [p, b], confirm: true),
        GridEntry('ثس', [dr, b], confirm: true),
        GridEntry('ثج', [b, p], confirm: true),
        GridEntry('تح', [dr, b], confirm: true),
      ],
    ],
  ),
  lessonGrid(
    takhti: 2,
    page: 2,
    columns: 5,
    gridLeft: 0.075,
    gridWidth: 0.85,
    gridTop: 0.055,
    gridBottom: 0.935,
    rows: const [
      [
        GridEntry('نخ', [dr, g], confirm: true),
        GridEntry('یح', [dr, b], confirm: true),
        GridEntry('بج', [p, b], confirm: true),
        GridEntry('یم', [dr, b], confirm: true),
        GridEntry('بم', [dr, b], confirm: true),
      ],
      [
        GridEntry('نم', [dr, b]),
        GridEntry('تم', [dr, b]),
        GridEntry('ثم', [dr, p]),
        GridEntry('بى', [b, dr]),
        GridEntry('يى', [p, dr]),
      ],
      [
        GridEntry('نى', [p, b]),
        GridEntry('تى', [dr, b]),
        GridEntry('ثى', [p, b], confirm: true),
        GridEntry('نبل', [dr, p, b], confirm: true),
        GridEntry('تنل', [dr, p, b], confirm: true),
      ],
      [
        GridEntry('بیل', [p, b, b], confirm: true),
        GridEntry('یتل', [p, dr, b], confirm: true),
        GridEntry('ثثل', [p, dr, b], confirm: true),
        GridEntry('نبن', [b, p, dr], confirm: true),
        GridEntry('بنن', [p, dr, p], confirm: true),
      ],
      [
        GridEntry('تین', [b, dr, b], confirm: true),
        GridEntry('یتن', [p, dr, b], confirm: true),
        GridEntry('ثثن', [p, dr, p], confirm: true),
        GridEntry('ج', [p]),
        GridEntry('ح', [b]),
      ],
      [
        GridEntry('خ', [g]),
        GridEntry('حث', [b, p], confirm: true),
        GridEntry('خب', [g, dr], confirm: true),
        GridEntry('جت', [b, p], confirm: true),
        GridEntry('تحت', [dr, p, dr], confirm: true),
      ],
      [
        GridEntry('یجب', [b, p, b], confirm: true),
        GridEntry('بخت', [p, g, p], confirm: true),
        GridEntry('ة', [dr], confirm: true),
        GridEntry('ه', [b]),
        GridEntry('بة', [p, dr], confirm: true),
      ],
      [
        GridEntry('یہ', [p, dr], confirm: true),
        GridEntry('تہ', [dr, b], confirm: true),
        GridEntry('نته', [b, p, b], confirm: true),
        GridEntry('ہ', [dr]),
        GridEntry('یہب', [p, dr, p], confirm: true),
      ],
      [
        GridEntry('بہا', [p, dr, dr], confirm: true),
        GridEntry('بہم', [p, dr, b], confirm: true),
        GridEntry('د', [b]),
        GridEntry('ذ', [p]),
        GridEntry('جد', [p, b], confirm: true),
      ],
      [
        GridEntry('خذ', [g, b], confirm: true),
        GridEntry('ر', [g], confirm: true),
        GridEntry('ز', [p]),
        GridEntry('جر', [b, g], confirm: true),
        GridEntry('خز', [b, g], confirm: true),
      ],
    ],
  ),
  lessonGrid(
    takhti: 2,
    page: 3,
    columns: 5,
    gridLeft: 0.075,
    gridWidth: 0.85,
    gridTop: 0.055,
    gridBottom: 0.82,
    rows: const [
      [
        GridEntry('ر', [g]),
        GridEntry('ز', [b]),
        GridEntry('یر', [g, b], confirm: true),
        GridEntry('تز', [dr, b], confirm: true),
        GridEntry('س', [b]),
      ],
      [
        GridEntry('ش', [p]),
        GridEntry('سل', [p, b], confirm: true),
        GridEntry('شل', [b, p], confirm: true),
        GridEntry('ص', [g]),
        GridEntry('ض', [g]),
      ],
      [
        GridEntry('ط', [g]),
        GridEntry('ظ', [g]),
        GridEntry('صب', [b, g], confirm: true),
        GridEntry('طب', [g, dr], confirm: true),
        GridEntry('ضا', [b, g], confirm: true),
      ],
      [
        GridEntry('ظا', [g, b], confirm: true),
        GridEntry('ع', [b]),
        GridEntry('غ', [g]),
        GridEntry('ء', [b]),
        GridEntry('عز', [dr, b], confirm: true),
      ],
      [
        GridEntry('غر', [g, b], confirm: true),
        GridEntry('صع', [dr, g], confirm: true),
        GridEntry('ضغ', [g, g], confirm: true),
        GridEntry('بعد', [b, p, b], confirm: true),
        GridEntry('تغذ', [p, g, b], confirm: true),
      ],
      [
        GridEntry('أ', [dr], confirm: true),
        GridEntry('ؤ', [b], confirm: true),
        GridEntry('ئ', [dr], confirm: true),
        GridEntry('ف', [p]),
        GridEntry('ق', [g]),
      ],
      [
        GridEntry('و', [b]),
        GridEntry('قو', [g, b], confirm: true),
        GridEntry('فو', [p, b], confirm: true),
        GridEntry('فقل', [dr, g, b], confirm: true),
        GridEntry('قفل', [g, b, dr], confirm: true),
      ],
      [
        GridEntry('یف', [p, b], confirm: true),
        GridEntry('م', [dr]),
        GridEntry('مـ', [b, b]),
        GridEntry('حم', [p, b], confirm: true),
        GridEntry('لم', [p, b], confirm: true),
      ],
      [
        GridEntry('تمـ', [dr, p, p], span: 2, confirm: true),
        GridEntry('تمت', [dr, p, b], span: 2, confirm: true),
      ],
    ],
  ),
];

List<QaidaLessonItem> takhtiTwoLessonItems() => takhtiTwoPages.lessonItems(2);

const b = QaidaColorGroup.black;
const r = QaidaColorGroup.red;
const dr = QaidaColorGroup.darkRed;
const p = QaidaColorGroup.purple;
const g = QaidaColorGroup.green;
