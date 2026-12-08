import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/clock_provider.dart';
import '../../../domain/entities/device.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/room_snapshot.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../router/routes.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/device_status_chip.dart';
import '../../widgets/section_header.dart';

class DeviceStrip extends StatelessWidget {
  const DeviceStrip({super.key, required this.room});

  final RoomSnapshot room;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Devices'),
        const SizedBox(height: AppSpace.header),
        if (room.devices.isEmpty)
          AppCard(
            child: Text(
              'No devices in this room yet. Assign them in the Devices tab.',
              style: context.text.bodyMuted,
            ),
          )
        else
          for (final device in room.devices) ...[
            DeviceChip(device: device, room: room),
            if (device != room.devices.last) const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class DeviceChip extends ConsumerWidget {
  const DeviceChip({super.key, required this.device, required this.room});

  final Device device;
  final RoomSnapshot room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final status = ref.watch(deviceStatusProvider((device, room.thresholds)));
    final now = ref.watch(clockProvider);
    final isCounter = device.type == DeviceType.counter;
    final seen = device.lastSeen;
    final facts = <(String, bool)>[
      if (isCounter) ...[
        (
          device.sensorReady == false
              ? 'Sensor not ready'
              : device.baselineReady == true
              ? 'Calibrated'
              : 'Not calibrated',
          device.sensorReady != false && device.baselineReady == true,
        ),
      ] else if (device.timeSynced != null)
        (
          device.timeSynced! ? 'Time synced' : 'Time not synced',
          device.timeSynced!,
        ),
    ];
    final lastSeen = seen == null
        ? 'Never seen'
        : 'Last seen ${relativeTime(seen, now)}';
    return AppCard(
      onTap: () => context.push(Routes.device(device.deviceId)),
      semanticLabel:
          '${deviceTypeLabel(device.type)} ${device.deviceId}, ${deviceStatusLabel(status)}. '
          '${facts.map((f) => f.$1).join(', ')}. $lastSeen',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  deviceTypeIcon(device.type),
                  size: 18,
                  color: tokens.textBody,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    deviceTypeLabel(device.type),
                    style: context.text.bodyStrong,
                  ),
                ),
                DeviceStatusChip(status: status),
                const SizedBox(width: 4),
                Icon(
                  SolarIconsOutline.altArrowRight,
                  size: 16,
                  color: tokens.textMuted,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              device.deviceId,
              style: context.text.secondary,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final (text, ok) in facts)
                  _Fact(
                    text: text,
                    icon: ok
                        ? SolarIconsOutline.checkCircle
                        : SolarIconsOutline.dangerTriangle,
                    color: ok ? tokens.good.fg : tokens.elevated.fg,
                  ),
                _Fact(
                  text: lastSeen,
                  icon: SolarIconsOutline.clockCircle,
                  color: tokens.textMuted,
                ),
              ],
            ),
            if (device.restartDetection == RestartDetection.weak) ...[
              const SizedBox(height: 8),
              Text(
                'Weak restart detection: a counter restart may be missed',
                style: context.text.secondary,
              ),
            ],
            if (device.calibrationSuspect) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    SolarIconsOutline.dangerTriangle,
                    size: 16,
                    color: tokens.elevated.fg,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Calibration may be wrong: it ran while CO2 was rising, so someone may have been in the doorway',
                      style: context.text.secondaryMedium.copyWith(
                        color: tokens.elevated.fg,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.text, required this.icon, required this.color});

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          style: context.text.secondaryMedium.copyWith(color: color),
        ),
      ),
    ],
  );
}
