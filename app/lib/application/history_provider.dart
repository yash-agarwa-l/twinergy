import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/daily_summary.dart';
import '../domain/entities/enums.dart';
import '../domain/entities/heatmap.dart';
import '../domain/entities/history.dart';
import '../domain/entities/room_snapshot.dart';
import '../domain/services/freshness.dart';
import '../domain/services/ist.dart';
import 'app_active_provider.dart';
import 'clock_provider.dart';
import 'repositories.dart';
import 'room_provider.dart';

enum HistoryRange { live60, today, hours24, days7, days30, custom }

class HistorySelection {
  const HistorySelection({
    this.range = HistoryRange.today,
    this.customFrom,
    this.customTo,
  });

  final HistoryRange range;

  /// Calendar days for [HistoryRange.custom]; both ends are included.
  final DateTime? customFrom;
  final DateTime? customTo;

  @override
  bool operator ==(Object other) =>
      other is HistorySelection &&
      other.range == range &&
      other.customFrom == customFrom &&
      other.customTo == customTo;

  @override
  int get hashCode => Object.hash(range, customFrom, customTo);
}

/// The range chosen on the history screen for one room.
final historySelectionProvider =
    NotifierProvider.family<HistorySelectionNotifier, HistorySelection, String>(
      HistorySelectionNotifier.new,
    );

class HistorySelectionNotifier extends Notifier<HistorySelection> {
  HistorySelectionNotifier(this.roomId);

  final String roomId;

  @override
  HistorySelection build() => const HistorySelection();

  void select(HistoryRange range) => state = HistorySelection(
    range: range,
    customFrom: state.customFrom,
    customTo: state.customTo,
  );

  void selectCustom(DateTime from, DateTime to) => state = HistorySelection(
    range: HistoryRange.custom,
    customFrom: from,
    customTo: to,
  );
}

/// The time window a selection covers when it is looked at at [now].
({DateTime from, DateTime to}) historyWindow(HistorySelection s, DateTime now) {
  switch (s.range) {
    case HistoryRange.live60:
      return (from: now.subtract(const Duration(minutes: 60)), to: now);
    case HistoryRange.today:
      return (from: startOfIstDay(now), to: now);
    case HistoryRange.hours24:
      return (from: now.subtract(const Duration(hours: 24)), to: now);
    case HistoryRange.days7:
      return (from: now.subtract(const Duration(days: 7)), to: now);
    case HistoryRange.days30:
      return (from: now.subtract(const Duration(days: 30)), to: now);
    case HistoryRange.custom:
      final from = startOfIstDay(s.customFrom ?? now);
      final end = startOfIstDay(s.customTo ?? now).add(const Duration(days: 1));
      return (from: from, to: end.isAfter(now) ? now : end);
  }
}

class HistoryQuery {
  const HistoryQuery(this.roomId, this.selection);

  final String roomId;
  final HistorySelection selection;

  @override
  bool operator ==(Object other) =>
      other is HistoryQuery &&
      other.roomId == roomId &&
      other.selection == selection;

  @override
  int get hashCode => Object.hash(roomId, selection);
}

final historyProvider = FutureProvider.autoDispose
    .family<History, HistoryQuery>((ref, query) {
      final window = historyWindow(query.selection, ref.read(clockProvider));
      return ref
          .watch(roomRepositoryProvider)
          .history(query.roomId, from: window.from, to: window.to);
    });

/// History for the range currently chosen for the room; refresh with
/// `ref.invalidate(historyProvider(HistoryQuery(roomId, selection)))`.
final selectedHistoryProvider = Provider.autoDispose
    .family<AsyncValue<History>, String>((ref, roomId) {
      final selection = ref.watch(historySelectionProvider(roomId));
      return ref.watch(historyProvider(HistoryQuery(roomId, selection)));
    });

/// Last 60 minutes. Live updates add points; a refetch every 30 s replaces the series
/// in place, so the chart never goes back to loading.
final liveHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<LiveHistoryNotifier, History, String>(LiveHistoryNotifier.new);

class LiveHistoryNotifier extends AsyncNotifier<History> {
  LiveHistoryNotifier(this.roomId);

  static const _window = Duration(minutes: 60);
  static const _reloadEvery = Duration(seconds: 30);
  static const _minGap = Duration(seconds: 4);

  final String roomId;

  @override
  Future<History> build() {
    final timer = Timer.periodic(_reloadEvery, (_) => _reload());
    ref.onDispose(timer.cancel);
    ref.listen(roomProvider(roomId), (_, room) {
      final value = room.value;
      if (value != null) _append(value);
    });
    return _load();
  }

  Future<History> _load() {
    final now = ref.read(clockProvider);
    return ref
        .read(roomRepositoryProvider)
        .history(roomId, from: now.subtract(_window), to: now);
  }

  Future<void> _reload() async {
    if (!ref.read(appActiveProvider)) return;
    try {
      final history = await _load();
      if (ref.mounted) state = AsyncData(history);
    } on Object {
      // Keep showing the last series.
    }
  }

  void _append(RoomSnapshot room) {
    final current = state.value;
    if (current == null) return;
    final now = ref.read(clockProvider);
    final air = room.air;
    final counter = room.occupancy;
    bool isLive(DateTime t) =>
        freshnessAt(t, now, room.thresholds) == Freshness.live;
    final airLive = air != null && isLive(air.updatedAt);
    final counterLive = counter != null && isLive(counter.updatedAt);
    if (!airLive && !counterLive) return;

    final t = [
      if (airLive) air.updatedAt,
      if (counterLive) counter.updatedAt,
    ].reduce((a, b) => a.isAfter(b) ? a : b);
    final last = current.points.isEmpty ? null : current.points.last.t;
    if (last != null && t.difference(last) < _minGap) return;

    final from = now.subtract(_window);
    final point = HistoryPoint(
      t: t,
      co2: airLive ? air.co2Ppm : null,
      temperature: airLive ? air.temperatureC : null,
      humidity: airLive ? air.humidityPct : null,
      count: counterLive ? counter.count : null,
    );
    state = AsyncData(
      current.copyWith(
        from: from,
        to: t.isAfter(now) ? t : now,
        points: [
          for (final p in current.points)
            if (!p.t.isBefore(from)) p,
          point,
        ],
      ),
    );
  }
}

typedef DaysQuery = ({String roomId, int days});

/// Per-day totals for the last `days` days, oldest first.
final dailySummariesProvider = FutureProvider.autoDispose
    .family<List<DailySummary>, DaysQuery>((ref, q) {
      final now = ref.read(clockProvider);
      return ref
          .watch(roomRepositoryProvider)
          .daily(
            q.roomId,
            from: startOfIstDay(now).subtract(Duration(days: q.days - 1)),
            to: now,
          );
    });

/// Average people per weekday and hour over the last `days` days.
final heatmapProvider = FutureProvider.autoDispose.family<Heatmap, DaysQuery>((
  ref,
  q,
) {
  final now = ref.read(clockProvider);
  return ref
      .watch(roomRepositoryProvider)
      .heatmap(
        q.roomId,
        from: startOfIstDay(now).subtract(Duration(days: q.days - 1)),
        to: now,
      );
});
