import 'room_snapshot.dart';

class OverviewSummary {
  const OverviewSummary({
    required this.occupied,
    required this.vacant,
    required this.unconfirmed,
    required this.activeAlerts,
    required this.devicesOffline,
  });

  final int occupied;
  final int vacant;
  final int unconfirmed;
  final int activeAlerts;
  final int devicesOffline;
}

class FloorGroup {
  const FloorGroup({required this.floor, required this.rooms});

  final int floor;
  final List<RoomSnapshot> rooms;
}

class HostelGroup {
  const HostelGroup({required this.hostel, required this.floors});

  final String hostel;
  final List<FloorGroup> floors;
}
