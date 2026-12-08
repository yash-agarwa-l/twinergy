import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/history_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/app_card.dart';
import '../../widgets/async_view.dart';
import '../../widgets/chart/room_chart.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/skeleton.dart';

class HistoryChartSection extends ConsumerWidget {
  const HistoryChartSection({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(selectedHistoryProvider(roomId));
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: AsyncView(
        value: value,
        onRetry: () {
          final selection = ref.read(historySelectionProvider(roomId));
          ref.invalidate(historyProvider(HistoryQuery(roomId, selection)));
        },
        loading: const SkeletonBox(height: 260, radius: 12),
        data: (history) => history.hasData
            ? RoomChart(history: history, height: 240)
            : const EmptyState(
                icon: SolarIconsOutline.chartSquare,
                title: 'No data in this range',
                message: 'Try a longer range or another day.',
              ),
      ),
    );
  }
}

const historyGap = SizedBox(height: AppSpace.section);
