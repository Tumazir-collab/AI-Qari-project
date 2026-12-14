/// Calendar widgets use Karachi civil dates (UTC+05:00), as do server rewards.
abstract final class LearningDate {
  static const offset = Duration(hours: 5);

  static DateTime today([DateTime? instant]) {
    final pakistan = (instant ?? DateTime.now()).toUtc().add(offset);
    return DateTime(pakistan.year, pakistan.month, pakistan.day);
  }

  static DateTime startUtc(DateTime civilDate) => DateTime.utc(
    civilDate.year,
    civilDate.month,
    civilDate.day,
  ).subtract(offset);

  static String iso(DateTime civilDate) =>
      '${civilDate.year}-${civilDate.month.toString().padLeft(2, '0')}-${civilDate.day.toString().padLeft(2, '0')}';

  /// Use UTC arithmetic across device daylight-saving changes.
  static DateTime addDays(DateTime civilDate, int days) {
    final shifted = DateTime.utc(
      civilDate.year,
      civilDate.month,
      civilDate.day + days,
    );
    return DateTime(shifted.year, shifted.month, shifted.day);
  }
}
