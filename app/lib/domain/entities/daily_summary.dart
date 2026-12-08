class DailySummary {
  const DailySummary({
    required this.date,
    required this.peakCount,
    required this.hoursOccupied,
    required this.hoursVacant,
    required this.avgCo2,
    required this.peakCo2,
    required this.minutesHighCo2,
  });

  /// IST calendar day, `YYYY-MM-DD`.
  final String date;
  final int? peakCount;
  final double hoursOccupied;
  final double hoursVacant;
  final double? avgCo2;
  final int? peakCo2;
  final int minutesHighCo2;
}
