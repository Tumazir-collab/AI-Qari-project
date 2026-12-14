/// Birth year only, so age is approximate.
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
