import 'room_event.dart';

class HistoryPoint {
  const HistoryPoint({
    required this.t,
    this.co2,
    this.temperature,
    this.humidity,
    this.count,
  });

  final DateTime t;
  final int? co2;
  final double? temperature;
  final double? humidity;
  final int? count;

  bool get hasData => co2 != null || count != null;
}

class History {
  const History({
    required this.from,
    required this.to,
    required this.stepSeconds,
    required this.points,
    required this.events,
  });

  final DateTime from;
  final DateTime to;
  final int stepSeconds;
  final List<HistoryPoint> points;
  final List<RoomEvent> events;

  bool get hasData => points.any((p) => p.hasData);

  History copyWith({
    DateTime? from,
    DateTime? to,
    List<HistoryPoint>? points,
    List<RoomEvent>? events,
  }) => History(
    from: from ?? this.from,
    to: to ?? this.to,
    stepSeconds: stepSeconds,
    points: points ?? this.points,
    events: events ?? this.events,
  );
}
