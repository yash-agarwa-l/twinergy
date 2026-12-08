import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/devices_provider.dart';
import '../../../application/live_rooms_provider.dart';
import '../../../domain/entities/device.dart';
import '../../../domain/entities/enums.dart';
import '../../format/formatters.dart';
import '../../router/routes.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_icon_button.dart';
import '../../widgets/async_view.dart';
import '../../widgets/buttons.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/page_scaffold.dart';
import '../../widgets/section_header.dart';
import '../../widgets/toast.dart';
import 'add_room_sheet.dart';
import 'device_tile.dart';
import 'room_options.dart';

class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  Future<void> _addRoom(BuildContext context) async {
    final room = await showAddRoomSheet(context);
    if (room != null && context.mounted) {
      showToast(context, 'Room ${room.name} added');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(devicesProvider);
    return PageScaffold(
      actions: [
        AppIconButton(
          icon: SolarIconsOutline.addCircle,
          label: 'Add room',
          onPressed: () => _addRoom(context),
        ),
      ],
      onRefresh: () async {
        await Future.wait([
          ref.refresh(devicesProvider.future),
          ref.read(liveRoomsProvider.notifier).refresh(),
        ]);
      },
      children: [
        AsyncView(
          value: value,
          onRetry: () => ref.invalidate(devicesProvider),
          data: (devices) => devices.isEmpty
              ? EmptyState(
                  icon: SolarIconsOutline.cpu,
                  title: 'No devices yet',
                  message:
                      'A device shows up here by itself the first time it sends data. '
                      'Switch it on, let it connect to Wi-Fi and wait a few seconds.',
                  action: QuietButton(
                    label: 'Add room',
                    icon: SolarIconsOutline.addCircle,
                    onPressed: () => _addRoom(context),
                  ),
                )
              : _DeviceList(devices: devices),
        ),
      ],
    );
  }
}

class _DeviceList extends ConsumerWidget {
  const _DeviceList({required this.devices});

  final List<Device> devices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(roomOptionsProvider);
    final fresh = devices.where((d) => !d.isAssigned).toList();
    final groups = <String, List<Device>>{};
    for (final device in devices.where((d) => d.isAssigned)) {
      groups.putIfAbsent(device.roomId!, () => []).add(device);
    }
    final ids = groups.keys.toList()
      ..sort((a, b) {
        final x = options.byId(a);
        final y = options.byId(b);
        if (x != null && y != null) {
          return options.rooms.indexOf(x).compareTo(options.rooms.indexOf(y));
        }
        return (groups[a]!.first.roomName ?? a).compareTo(
          groups[b]!.first.roomName ?? b,
        );
      });
    final attention = devices
        .where(
          (d) =>
              d.status == DeviceStatus.offline ||
              d.status == DeviceStatus.faulty,
        )
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Devices', style: context.text.roomTitle),
        const SizedBox(height: 4),
        Text(
          attention == 0
              ? '${devices.length} in total, all reporting'
              : '${devices.length} in total, $attention need attention',
          style: context.text.bodyMuted.copyWith(
            color: attention == 0 ? null : context.tokens.high.fg,
          ),
        ),
        if (fresh.isNotEmpty) ...[
          const SizedBox(height: AppSpace.section),
          SectionHeader('New devices'),
          const SizedBox(height: 4),
          Text(
            'These reported in but belong to no room yet.',
            style: context.text.secondary,
          ),
          const SizedBox(height: AppSpace.header),
          for (final device in fresh) ...[
            DeviceTile(device: device, showAssign: true),
            const SizedBox(height: 12),
          ],
        ],
        for (final id in ids) ...[
          const SizedBox(height: AppSpace.section),
          _RoomHeader(
            roomId: id,
            name: options.byId(id)?.name ?? groups[id]!.first.roomName ?? id,
            location: options.byId(id) == null
                ? null
                : '${options.byId(id)!.hostel} • ${floorName(options.byId(id)!.floor)}',
          ),
          const SizedBox(height: AppSpace.header),
          for (final device in groups[id]!) ...[
            DeviceTile(device: device),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }
}

class _RoomHeader extends StatelessWidget {
  const _RoomHeader({required this.roomId, required this.name, this.location});

  final String roomId;
  final String name;
  final String? location;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    header: true,
    label: 'Room $name${location == null ? '' : ', $location'}',
    excludeSemantics: true,
    child: InkWell(
      onTap: () => context.push(Routes.room(roomId)),
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpace.touch),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, style: context.text.sectionTitle),
                  if (location != null)
                    Text(location!, style: context.text.secondary),
                ],
              ),
            ),
            Icon(
              SolarIconsOutline.altArrowRight,
              size: 18,
              color: context.tokens.textMuted,
            ),
          ],
        ),
      ),
    ),
  );
}
