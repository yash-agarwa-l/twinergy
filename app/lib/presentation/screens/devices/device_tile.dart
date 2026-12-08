import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../domain/entities/device.dart';
import '../../../domain/entities/enums.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../router/routes.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/buttons.dart';
import 'assign_room_sheet.dart';
import 'live_device_text.dart';
import '../../widgets/toast.dart';

class DeviceTile extends ConsumerWidget {
  const DeviceTile({super.key, required this.device, this.showAssign = false});

  final Device device;

  /// New devices carry an Assign button.
  final bool showAssign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final status = ref.watch(liveDeviceStatusProvider(device));
    final problem =
        status == DeviceStatus.offline || status == DeviceStatus.faulty;
    return AppCard(
      highlight: problem,
      onTap: () => context.push(Routes.device(device.deviceId)),
      semanticLabel:
          '${device.deviceId}, ${deviceTypeLabel(device.type)}, ${deviceStatusLabel(status)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                deviceTypeIcon(device.type),
                size: 22,
                color: problem ? tokens.goldText : tokens.textMuted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.deviceId,
                      style: context.text.bodyStrong,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      deviceTypeLabel(device.type),
                      style: context.text.secondary,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              LiveDeviceStatusChip(device: device),
            ],
          ),
          const SizedBox(height: 12),
          Container(height: 1, color: tokens.hairline),
          const SizedBox(height: 12),
          Wrap(
            spacing: 24,
            runSpacing: 10,
            children: [
              _Fact(
                label: 'Last seen',
                child: LiveLastSeen(
                  lastSeen: device.lastSeen,
                  style: context.text.bodyStrong,
                ),
              ),
              _Fact(
                label: 'Uptime',
                child: Text(
                  device.uptimeMs == null || status == DeviceStatus.offline
                      ? '—'
                      : formatDuration(
                          Duration(milliseconds: device.uptimeMs!),
                        ),
                  style: context.text.bodyStrong,
                ),
              ),
              _Fact(
                label: 'Restarts, 24 h',
                child: Text(
                  '${device.restarts24h}',
                  style: context.text.bodyStrong,
                ),
              ),
            ],
          ),
          if (status == DeviceStatus.faulty)
            _Note(
              icon: SolarIconsOutline.dangerTriangle,
              text: 'Sending data, but its sensor is not working.',
              color: tokens.high.fg,
            ),
          if (device.calibrationSuspect)
            _Note(
              icon: SolarIconsOutline.tuning,
              text: 'Calibration may be wrong. Open for details.',
              color: tokens.elevated.fg,
            ),
          if (showAssign) ...[
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'Assign',
              icon: SolarIconsOutline.mapPoint,
              onPressed: () async {
                final room = await showAssignSheet(context, device);
                if (room != null && context.mounted) {
                  showToast(context, '${device.deviceId} assigned to $room');
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: context.text.micro),
      child,
    ],
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: context.text.secondary.copyWith(color: color),
          ),
        ),
      ],
    ),
  );
}
