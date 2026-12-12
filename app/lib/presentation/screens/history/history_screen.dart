import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/history_provider.dart';
import '../../../application/live_rooms_provider.dart';
import '../../../application/room_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/error_state.dart';
import '../../widgets/page_scaffold.dart';
import '../../widgets/split_columns.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton.dart';
import 'daily_section.dart';
import 'export_button.dart';
import 'heatmap_section.dart';
import 'history_chart_section.dart';
import 'range_picker.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key, required this.roomId});

  final String roomId;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(historyProvider);
    ref.invalidate(heatmapProvider);
    ref.invalidate(dailySummariesProvider);
    await ref.read(liveRoomsProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(roomProvider(roomId));
    final name = ref.watch(roomProvider(roomId).select((v) => v.value?.name));
    if (name == null) {
      return PageScaffold(
        title: 'History',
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
    return PageScaffold(
      title: '$name history',
      showBack: true,
      maxWidth: AppSpace.wideMaxWidth,
      onRefresh: () => _refresh(ref),
      children: [
        RangePicker(roomId: roomId),
        const SizedBox(height: 4),
        HistoryChartSection(roomId: roomId),
        historyGap,
        SplitColumns(
          gap: historyGap,
          left: [HeatmapSection(roomId: roomId)],
          right: [
            DailySection(roomId: roomId),
            historyGap,
            const SectionHeader('Export'),
            const SizedBox(height: AppSpace.header),
            ExportSection(roomId: roomId),
          ],
        ),
      ],
    );
  }
}
