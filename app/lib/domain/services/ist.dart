const istOffset = Duration(hours: 5, minutes: 30);

/// Shifts an instant so that its UTC fields read as IST wall-clock time.
DateTime toIst(DateTime instant) => instant.toUtc().add(istOffset);

DateTime startOfIstDay(DateTime instant) {
  final ist = toIst(instant);
  return DateTime.utc(ist.year, ist.month, ist.day).subtract(istOffset);
}

String istDateKey(DateTime instant) {
  final ist = toIst(instant);
  final month = ist.month.toString().padLeft(2, '0');
  final day = ist.day.toString().padLeft(2, '0');
  return '${ist.year}-$month-$day';
}
