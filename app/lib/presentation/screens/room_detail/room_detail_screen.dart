import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/events_provider.dart';
import '../../../application/history_provider.dart';
import '../../../application/live_rooms_provider.dart';
import '../../../application/room_provider.dart';
import '../../router/routes.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/app_icon_button.dart';
import '../../widgets/error_state.dart';
import '../../widgets/page_scaffold.dart';
import '../../widgets/split_columns.dart';
import '../../widgets/skeleton.dart';
import 'air_panel.dart';
import 'device_strip.dart';
import 'event_log.dart';
import 'live_chart_section.dart';
import 'occupancy_panel.dart';
import 'reset_count.dart';

class RoomDetailScreen extends ConsumerWidget {
  const RoomDetailScreen({super.key, required this.roomId});

  final String roomId;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(liveHistoryProvider(roomId));
    ref.invalidate(roomEventsProvider(roomId));
    await ref.read(liveRoomsProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(roomProvider(roomId));
    final room = value.value;
    if (room == null) {
      return PageScaffold(
        title: 'Room',
        showBack: true,
        children: [
          if (value.hasError)
            ErrorState.fromError(
              value.error!,
              onRetry: () => ref.read(liveRoomsProvider.notifier).refresh(),
            )
          else
            const LoadingSkeleton(),
        ],
      );
    }
    const gap = SizedBox(height: AppSpace.section);
    return PageScaffold(
      title: room.name,
      showBack: true,
      maxWidth: AppSpace.wideMaxWidth,
      onRefresh: () => _refresh(ref),
      actions: [
        AppIconButton(
          icon: SolarIconsOutline.history,
          label: 'History',
          onPressed: () => context.push(Routes.roomHistory(roomId)),
        ),
        AppIconButton(
          icon: SolarIconsOutline.settings,
          label: 'Room settings',
          onPressed: () => context.push(Routes.roomSettings(roomId)),
        ),
      ],
      children: [
        SplitColumns(
          gap: gap,
          left: [
            OccupancyPanel(room: room),
            gap,
            AirPanel(room: room),
            VentilationHint(room: room),
            gap,
            LiveChartSection(roomId: roomId),
          ],
          right: [
            DeviceStrip(room: room),
            gap,
            EventLog(roomId: roomId),
            gap,
            ResetCountSection(room: room),
          ],
        ),
      ],
    );
  }
}
