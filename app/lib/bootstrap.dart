import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import 'application/repositories.dart';
import 'application/settings_provider.dart';
import 'data/api_alert_repository.dart';
import 'data/api_client.dart';
import 'data/api_device_repository.dart';
import 'data/api_export_repository.dart';
import 'data/api_room_repository.dart';
import 'data/csv/csv_sharer.dart';
import 'data/http_server_probe.dart';
import 'data/live_socket.dart';
import 'data/prefs_settings_repository.dart';

/// Binds the abstract repositories to the HTTP and WebSocket implementations. The client
/// is rebuilt, and the socket reconnected, whenever the base URL or admin key changes.
List<Override> buildOverrides(SharedPreferences prefs) {
  final client = Provider<ApiClient>((ref) {
    final settings = ref.watch(settingsProvider);
    final api = ApiClient(
      baseUrl: settings.baseUrl,
      adminKey: settings.adminKey,
    );
    ref.onDispose(api.close);
    return api;
  });
  return [
    settingsRepositoryProvider.overrideWithValue(
      PrefsSettingsRepository(prefs),
    ),
    serverProbeProvider.overrideWithValue(HttpServerProbe()),
    csvSharerProvider.overrideWithValue(PlatformCsvSharer()),
    roomRepositoryProvider.overrideWith(
      (ref) => ApiRoomRepository(ref.watch(client)),
    ),
    deviceRepositoryProvider.overrideWith(
      (ref) => ApiDeviceRepository(ref.watch(client)),
    ),
    alertRepositoryProvider.overrideWith(
      (ref) => ApiAlertRepository(ref.watch(client)),
    ),
    exportRepositoryProvider.overrideWith(
      (ref) => ApiExportRepository(ref.watch(client)),
    ),
    liveFeedProvider.overrideWith(
      (ref) => LiveSocket(ref.watch(settingsProvider.select((s) => s.baseUrl))),
    ),
  ];
}
