/// Average people count per weekday (Monday first) and IST hour; null means no data.
class Heatmap {
  const Heatmap(this.cells);

  final List<List<double?>> cells;

  double? get max {
    double? result;
    for (final row in cells) {
      for (final value in row) {
        if (value != null && (result == null || value > result)) result = value;
      }
    }
    return result;
  }

  bool get hasData => max != null;
}
