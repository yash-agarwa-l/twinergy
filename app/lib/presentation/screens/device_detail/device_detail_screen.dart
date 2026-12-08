import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/devices_provider.dart';
import '../../../domain/entities/device.dart';
import '../../format/labels.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/async_view.dart';
import '../../widgets/page_scaffold.dart';
import '../../widgets/section_header.dart';
import '../devices/live_device_text.dart';
import 'device_health_card.dart';
import 'device_notes.dart';
import 'device_room_card.dart';
import 'payload_card.dart';

class DeviceDetailScreen extends ConsumerWidget {
  const DeviceDetailScreen({super.key, required this.deviceId});

  final String deviceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = deviceDetailProvider(deviceId);
    final value = ref.watch(provider);
    return PageScaffold(
      title: 'Device',
      showBack: true,
      onRefresh: () => ref.refresh(provider.future),
      children: [
        AsyncView(
          value: value,
          onRetry: () => ref.invalidate(provider),
          data: (detail) => _Body(detail: detail),
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.detail});

  final DeviceDetail detail;

  @override
  Widget build(BuildContext context) {
    final device = detail.device;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              deviceTypeIcon(device.type),
              size: 24,
              color: context.tokens.textMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(device.deviceId, style: context.text.roomTitle),
                  Text(
                    deviceTypeLabel(device.type),
                    style: context.text.bodyMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            LiveDeviceStatusChip(device: device),
          ],
        ),
        DeviceWarnings(device: device),
        const SizedBox(height: AppSpace.section),
        SectionHeader('Room'),
        const SizedBox(height: AppSpace.header),
        DeviceRoomCard(device: device),
        const SizedBox(height: AppSpace.section),
        SectionHeader('Health'),
        const SizedBox(height: AppSpace.header),
        DeviceHealthCard(device: device),
        const SizedBox(height: AppSpace.section),
        SectionHeader('Last payload'),
        const SizedBox(height: AppSpace.header),
        PayloadCard(payload: detail.lastPayload),
      ],
    );
  }
}
