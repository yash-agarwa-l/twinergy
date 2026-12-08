import 'enums.dart';

class Alert {
  const Alert({
    required this.id,
    required this.roomId,
    required this.roomName,
    required this.deviceId,
    required this.type,
    required this.message,
    required this.startedAt,
    required this.endedAt,
    required this.acknowledgedBy,
    required this.acknowledgedAt,
  });

  final int id;
  final String? roomId;
  final String? roomName;
  final String? deviceId;
  final AlertType type;
  final String message;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? acknowledgedBy;
  final DateTime? acknowledgedAt;

  bool get isActive => endedAt == null;
  bool get isAcknowledged => acknowledgedAt != null;

  Duration durationAt(DateTime now) => (endedAt ?? now).difference(startedAt);
}
