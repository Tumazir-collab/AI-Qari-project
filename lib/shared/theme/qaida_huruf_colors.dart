import 'package:flutter/material.dart';

enum QaidaColorGroup {
  red('red', 'Red Huruf'),
  darkRed('darkRed', 'Dark red Huruf'),
  black('black', 'Black Huruf'),
  purple('purple', 'Purple Huruf'),
  green('green', 'Green Huruf'),
  blue('blue', 'Blue Huruf');

  const QaidaColorGroup(this.id, this.label);

  final String id;
  final String label;

  static QaidaColorGroup fromValue(String? value) {
    return QaidaColorGroup.values.firstWhere(
      (group) => group.id == value,
      orElse: () => QaidaColorGroup.black,
    );
  }
}

class QaidaHurufColorInfo {
  const QaidaHurufColorInfo({
    required this.group,
    required this.displayColor,
    this.meaningLabel,
    this.description,
  });

  final QaidaColorGroup group;
  final Color displayColor;
  final String? meaningLabel;
  final String? description;
}

abstract final class QaidaHurufColors {
  static const qaidaRed = Color(0xFFE3342F);
  static const qaidaDarkRed = Color(0xFF9E2A2B);
  static const qaidaBlack = Color(0xFF1F2933);
  static const qaidaPurple = Color(0xFF7B5AB6);
  static const qaidaGreen = Color(0xFF12965D);
  static const qaidaBlue = Color(0xFF009FE3);

  static const legend = <QaidaHurufColorInfo>[
    QaidaHurufColorInfo(group: QaidaColorGroup.red, displayColor: qaidaRed),
    QaidaHurufColorInfo(
      group: QaidaColorGroup.darkRed,
      displayColor: qaidaDarkRed,
    ),
    QaidaHurufColorInfo(group: QaidaColorGroup.black, displayColor: qaidaBlack),
    QaidaHurufColorInfo(
      group: QaidaColorGroup.purple,
      displayColor: qaidaPurple,
    ),
    QaidaHurufColorInfo(group: QaidaColorGroup.green, displayColor: qaidaGreen),
    QaidaHurufColorInfo(group: QaidaColorGroup.blue, displayColor: qaidaBlue),
  ];
}

abstract final class QaidaHurufColorResolver {
  static Color hurufColorForGroup(QaidaColorGroup group) {
    return switch (group) {
      QaidaColorGroup.red => QaidaHurufColors.qaidaRed,
      QaidaColorGroup.darkRed => QaidaHurufColors.qaidaDarkRed,
      QaidaColorGroup.black => QaidaHurufColors.qaidaBlack,
      QaidaColorGroup.purple => QaidaHurufColors.qaidaPurple,
      QaidaColorGroup.green => QaidaHurufColors.qaidaGreen,
      QaidaColorGroup.blue => QaidaHurufColors.qaidaBlue,
    };
  }

  static Color transliterationColorForGroup(QaidaColorGroup group) {
    return const Color(0xFF203B35);
  }

  static Color mutedHurufColorForLockedState(QaidaColorGroup group) {
    return hurufColorForGroup(group).withValues(alpha: 0.72);
  }
}
