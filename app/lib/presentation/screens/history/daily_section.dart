import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/clock_provider.dart';
import '../../../application/history_provider.dart';
import '../../../application/repositories.dart';
import '../../../application/room_provider.dart';
import '../../../domain/entities/daily_summary.dart';
import '../../format/formatters.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/async_view.dart';
import '../../widgets/buttons.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton.dart';

final _rangeDailyProvider = FutureProvider.autoDispose
    .family<List<DailySummary>, HistoryQuery>((ref, query) {
      final window = historyWindow(query.selection, ref.read(clockProvider));
      return ref
          .watch(roomRepositoryProvider)
          .daily(query.roomId, from: window.from, to: window.to);
    });

const _firstShown = 14;

class DailySection extends ConsumerStatefulWidget {
  const DailySection({super.key, required this.roomId});

  final String roomId;

  @override
  ConsumerState<DailySection> createState() => _DailySectionState();
}

class _DailySectionState extends ConsumerState<DailySection> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final selection = ref.watch(historySelectionProvider(widget.roomId));
    final query = HistoryQuery(widget.roomId, selection);
    final value = ref.watch(_rangeDailyProvider(query));
    final high =
        ref.watch(
          roomProvider(
            widget.roomId,
          ).select((v) => v.value?.thresholds.co2HighPpm),
        ) ??
        1200;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Daily summary'),
        const SizedBox(height: AppSpace.header),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: AsyncView(
            value: value,
            onRetry: () => ref.invalidate(_rangeDailyProvider(query)),
            loading: const SkeletonBox(height: 120, radius: 12),
            data: (days) {
              final list = days.reversed.toList();
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No data in this range',
                    style: context.text.bodyMuted,
                  ),
                );
              }
              final shown = _all ? list : list.take(_firstShown).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < shown.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, color: context.tokens.hairline),
                    _DayRow(day: shown[i], highLimit: high),
                  ],
                  if (list.length > shown.length)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: QuietButton(
                          label: 'Show all ${list.length} days',
                          onPressed: () => setState(() => _all = true),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.highLimit});

  final DailySummary day;
  final int highLimit;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final peak = day.peakCount;
    final avg = day.avgCo2;
    final peakCo2 = day.peakCo2;
    final lines = [
      ('People', peak == null ? 'No count' : 'Peak $peak'),
      (
        'Time',
        '${formatHours(day.hoursOccupied)} occupied, ${formatHours(day.hoursVacant)} vacant',
      ),
      (
        'CO2',
        avg == null
            ? 'No reading'
            : 'Avg ${avg.round()}, peak ${peakCo2 ?? '-'} ppm',
      ),
      (
        'Above limit',
        day.minutesHighCo2 == 0
            ? 'None above $highLimit ppm'
            : '${day.minutesHighCo2} min above $highLimit ppm',
      ),
    ];
    return Semantics(
      container: true,
      label: '${formatDateKey(day.date)}. ${lines.map((l) => l.$2).join('. ')}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(formatDateKey(day.date), style: context.text.bodyStrong),
            const SizedBox(height: 6),
            for (final (label, text) in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(label, style: context.text.secondary),
                    ),
                    Expanded(
                      child: Text(
                        text,
                        style: context.text.body.copyWith(
                          color:
                              label == 'Above limit' && day.minutesHighCo2 > 0
                              ? tokens.high.fg
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
