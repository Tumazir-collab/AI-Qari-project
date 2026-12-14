import '../../../shared/index.dart';
import '../data/practice_catalog.dart';

class QariGuide {
  const QariGuide({
    required this.id,
    required this.name,
    required this.assetPath,
  });

  final String id;
  final String name;
  final String assetPath;

  // Saved profiles use this legacy guide ID.
  static const defaultId = 'qari_guide_green';

  static const tumazir = QariGuide(
    id: defaultId,
    name: 'Qaria Tumazir',
    assetPath: AppAssets.qariaTumazir,
  );

  static const values = <QariGuide>[tumazir];

  static QariGuide byId(String? id) {
    return values.firstWhere((guide) => guide.id == id, orElse: () => tumazir);
  }

  /// These recordings belong to Tumazir.
  String? referenceAudioAsset(int takhtiNumber, String lessonItemId) =>
      id == defaultId
          ? catalogReferenceAudioAsset(takhtiNumber, lessonItemId)
          : null;
}
