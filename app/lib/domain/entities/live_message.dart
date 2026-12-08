import 'room_event.dart';
import 'room_snapshot.dart';

sealed class LiveMessage {
  const LiveMessage();
}

class LiveStatus extends LiveMessage {
  const LiveStatus({required this.connected});

  final bool connected;
}

class LiveRoomUpdate extends LiveMessage {
  const LiveRoomUpdate({required this.room, required this.serverTime});

  final RoomSnapshot room;
  final DateTime serverTime;
}

class LiveAlertsChanged extends LiveMessage {
  const LiveAlertsChanged();
}

class LiveRoomEvent extends LiveMessage {
  const LiveRoomEvent(this.event);

  final RoomEvent event;
}
