import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/device.dart';
import '../domain/entities/enums.dart';
import '../domain/entities/room_snapshot.dart';
import '../domain/entities/thresholds.dart';
import '../domain/services/freshness.dart';
import '../domain/services/room_rules.dart';
import 'app_active_provider.dart';

/// Server time minus phone time, so freshness does not depend on the phone's clock.
final serverOffsetProvider = NotifierProvider<ServerOffsetNotifier, Duration>(
  ServerOffsetNotifier.new,
);

class ServerOffsetNotifier extends Notifier<Duration> {
  @override
  Duration build() => Duration.zero;

  void observe(DateTime serverTime) {
    final offset = serverTime.difference(DateTime.now());
    if ((offset - state).abs() > const Duration(seconds: 1)) state = offset;
  }
}

/// Server-corrected "now", ticking every second while the app is in the foreground.
final clockProvider = NotifierProvider<ClockNotifier, DateTime>(
  ClockNotifier.new,
);

class ClockNotifier extends Notifier<DateTime> {
  DateTime _now() => DateTime.now().add(ref.read(serverOffsetProvider)).toUtc();

  @override
  DateTime build() {
    if (ref.watch(appActiveProvider)) {
      final timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => state = _now(),
      );
      ref.onDispose(timer.cancel);
    }
    return _now();
  }
}

/// Usage: `ref.watch(freshnessProvider((reading.updatedAt, room.thresholds)))`.
final freshnessProvider = Provider.autoDispose
    .family<Freshness, (DateTime?, Thresholds)>(
      (ref, key) => freshnessAt(key.$1, ref.watch(clockProvider), key.$2),
    );

final deviceStatusProvider = Provider.autoDispose
    .family<DeviceStatus, (Device, Thresholds)>(
      (ref, key) => deviceStatusAt(key.$1, ref.watch(clockProvider), key.$2),
    );

final roomFreshnessProvider = Provider.autoDispose
    .family<Freshness, RoomSnapshot>(
      (ref, room) => roomFreshness(room, ref.watch(clockProvider)),
    );

final counterHealthProvider = Provider.autoDispose
    .family<CounterHealth, RoomSnapshot>(
      (ref, room) => counterHealth(room, ref.watch(clockProvider)),
    );

final roomNeedsAttentionProvider = Provider.autoDispose
    .family<bool, RoomSnapshot>(
      (ref, room) => needsAttention(room, ref.watch(clockProvider)),
    );
