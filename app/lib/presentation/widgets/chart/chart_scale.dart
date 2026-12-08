import '../../../domain/entities/history.dart';
import '../../../domain/services/ist.dart';

class ValueAxis {
  const ValueAxis(this.min, this.max, this.ticks);

  final double min;
  final double max;
  final List<double> ticks;

  double fraction(num v) => (v - min) / (max - min);
}

/// Left axis: whole hundreds, never below 400 ppm at the bottom, at least up to 1000.
ValueAxis co2Axis(List<HistoryPoint> points) {
  final values = [for (final p in points) ?p.co2];
  var lo = 400.0;
  var hi = 1000.0;
  if (values.isNotEmpty) {
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    if (minValue < lo) lo = (minValue / 100).floor() * 100.0;
    if (maxValue > hi) hi = (maxValue / 200).ceil() * 200.0;
  }
  const divisions = 4;
  final step = ((hi - lo) / divisions / 50).ceil() * 50.0;
  return ValueAxis(lo, lo + step * divisions, [
    for (var i = 0; i <= divisions; i++) lo + step * i,
  ]);
}

/// Right axis: integers only.
ValueAxis countAxis(List<HistoryPoint> points) {
  final values = [for (final p in points) ?p.count];
  final peak = values.isEmpty ? 0 : values.reduce((a, b) => a > b ? a : b);
  final top = peak < 2 ? 2 : peak;
  final step = top <= 4 ? 1 : (top / 4).ceil();
  final max = (top / step).ceil() * step;
  return ValueAxis(0, max.toDouble(), [
    for (var v = 0; v <= max; v += step) v.toDouble(),
  ]);
}

class TimeTick {
  const TimeTick(this.time, this.dayLabel);

  final DateTime time;

  /// Show the date instead of the clock time.
  final bool dayLabel;
}

const _stepMinutes = [5, 10, 15, 30, 60, 120, 180, 360, 720, 1440, 2880, 10080];

/// Round IST times, about five across the range.
List<TimeTick> timeTicks(DateTime from, DateTime to) {
  final span = to.difference(from);
  if (span <= Duration.zero) return const [];
  final minutes = span.inMinutes;
  final step = _stepMinutes.firstWhere(
    (m) => minutes / m <= 5,
    orElse: () => _stepMinutes.last,
  );
  final stepMs = step * Duration.millisecondsPerMinute;
  final offsetMs = istOffset.inMilliseconds;
  final first =
      ((from.millisecondsSinceEpoch + offsetMs) / stepMs).ceil() * stepMs -
      offsetMs;
  final ticks = <TimeTick>[];
  for (var ms = first; ms <= to.millisecondsSinceEpoch; ms += stepMs) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    final midnight = (ms + offsetMs) % Duration.millisecondsPerDay == 0;
    ticks.add(
      TimeTick(
        t,
        step >= 1440 || (midnight && span > const Duration(hours: 20)),
      ),
    );
  }
  return ticks;
}
