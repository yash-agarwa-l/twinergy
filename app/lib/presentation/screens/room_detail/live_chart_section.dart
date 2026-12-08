import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/history_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/app_card.dart';
import '../../widgets/async_view.dart';
import '../../widgets/chart/room_chart.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton.dart';

class LiveChartSection extends ConsumerWidget {
  const LiveChartSection({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(liveHistoryProvider(roomId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Last 60 minutes'),
        const SizedBox(height: AppSpace.header),
        AppCard(
          child: AsyncView(
            value: value,
            onRetry: () => ref.invalidate(liveHistoryProvider(roomId)),
            loading: const SkeletonBox(height: 240, radius: 12),
            data: (history) => RoomChart(history: history, height: 220),
          ),
        ),
      ],
    );
  }
}
