import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/repositories/alert_repository.dart';
import '../domain/repositories/device_repository.dart';
import '../domain/repositories/export_repository.dart';
import '../domain/repositories/live_feed.dart';
import '../domain/repositories/room_repository.dart';
import '../domain/repositories/settings_repository.dart';

Never _unbound(String name) =>
    throw UnimplementedError('$name must be overridden in bootstrap.dart');

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => _unbound('settingsRepositoryProvider'),
);
final serverProbeProvider = Provider<ServerProbe>(
  (ref) => _unbound('serverProbeProvider'),
);
final roomRepositoryProvider = Provider<RoomRepository>(
  (ref) => _unbound('roomRepositoryProvider'),
);
final deviceRepositoryProvider = Provider<DeviceRepository>(
  (ref) => _unbound('deviceRepositoryProvider'),
);
final alertRepositoryProvider = Provider<AlertRepository>(
  (ref) => _unbound('alertRepositoryProvider'),
);
final exportRepositoryProvider = Provider<ExportRepository>(
  (ref) => _unbound('exportRepositoryProvider'),
);
final csvSharerProvider = Provider<CsvSharer>(
  (ref) => _unbound('csvSharerProvider'),
);
final liveFeedProvider = Provider<LiveFeed>(
  (ref) => _unbound('liveFeedProvider'),
);
