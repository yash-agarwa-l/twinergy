import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/clock_provider.dart';
import '../../../domain/entities/device.dart';
import '../../format/formatters.dart';
import '../../widgets/device_status_chip.dart';
import 'room_options.dart';

/// Status recomputed from the clock, so a silent device turns Stale, then Offline, by itself.
final liveDeviceStatusProvider = Provider.autoDispose.family(
  (ref, Device device) => ref.watch(
    deviceStatusProvider((
      device,
      ref.watch(roomThresholdsProvider(device.roomId)),
    )),
  ),
);

class LiveDeviceStatusChip extends ConsumerWidget {
  const LiveDeviceStatusChip({super.key, required this.device});

  final Device device;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      DeviceStatusChip(status: ref.watch(liveDeviceStatusProvider(device)));
}

/// "5s ago" that ticks; only this text rebuilds each second.
class LiveLastSeen extends ConsumerWidget {
  const LiveLastSeen({super.key, required this.lastSeen, this.style});

  final DateTime? lastSeen;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = lastSeen;
    if (at == null) return Text('Never', style: style);
    return Text(relativeTime(at, ref.watch(clockProvider)), style: style);
  }
}
