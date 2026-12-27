/// Coverage ratio helper. Pure Dart.
double coverageRatio(int? part, int? total) {
  if (part == null || total == null || total <= 0) return 0;
  return part / total;
}
