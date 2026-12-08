import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/alert.dart';
import '../domain/entities/enums.dart';
import '../domain/entities/live_message.dart';
import 'live_hub.dart';
import 'live_rooms_provider.dart';
import 'repositories.dart';
import 'settings_provider.dart';

/// Newest first. Refetches by itself when the server reports a change or the socket reconnects.
final alertsProvider = FutureProvider.autoDispose
    .family<List<Alert>, AlertStatus>((ref, status) {
      final subscription = ref.watch(liveHubProvider).messages.listen((
        message,
      ) {
        if (message is LiveAlertsChanged ||
            (message is LiveStatus && message.connected)) {
          ref.invalidateSelf();
        }
      });
      ref.onDispose(subscription.cancel);
      return ref.watch(alertRepositoryProvider).getAlerts(status);
    });

/// For the red dot on the Alerts tab: the alert list once loaded, else the rooms' own counts.
final activeAlertCountProvider = Provider<int>((ref) {
  final alerts = ref.watch(alertsProvider(AlertStatus.active)).value;
  if (alerts != null) return alerts.length;
  final rooms = ref.watch(liveRoomsProvider).rooms ?? const [];
  return rooms.fold(0, (sum, room) => sum + room.activeAlerts);
});

final alertActionsProvider = Provider<AlertActions>(AlertActions.new);

class AlertActions {
  AlertActions(this._ref);

  final Ref _ref;

  /// Records the display name from settings as the person who acknowledged. Throws a Failure.
  Future<void> acknowledge(Alert alert) async {
    final by = _ref.read(settingsProvider).actor;
    await _ref.read(alertRepositoryProvider).acknowledge(alert.id, by: by);
    _ref.invalidate(alertsProvider);
  }
}
