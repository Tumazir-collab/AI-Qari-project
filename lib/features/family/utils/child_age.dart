/// Approximate age in full years from calendar birth year (no birthday granularity).
int? approximateAgeFromBirthYear(int? birthYear, {DateTime? now}) {
  if (birthYear == null) {
    return null;
  }
  final y = (now ?? DateTime.now()).year;
  if (birthYear < 1900 || birthYear > y) {
    return null;
  }
  return y - birthYear;
}
