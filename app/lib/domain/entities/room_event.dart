import 'enums.dart';

class RoomEvent {
  const RoomEvent({
    required this.id,
    required this.roomId,
    required this.at,
    required this.type,
    required this.detail,
  });

  final int id;
  final String roomId;
  final DateTime at;
  final EventType type;
  final String detail;
}

class RoomEventPage {
  const RoomEventPage({required this.events, required this.nextBefore});

  final List<RoomEvent> events;
  final int? nextBefore;
}
