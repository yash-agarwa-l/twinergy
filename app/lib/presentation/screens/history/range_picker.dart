import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/clock_provider.dart';
import '../../../application/history_provider.dart';
import '../../../domain/services/ist.dart';
import '../../format/formatters.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/choice_pill.dart';

const _ranges = [
  (HistoryRange.today, 'Today'),
  (HistoryRange.hours24, '24 h'),
  (HistoryRange.days7, '7 days'),
  (HistoryRange.days30, '30 days'),
];

class RangePicker extends ConsumerWidget {
  const RangePicker({super.key, required this.roomId});

  final String roomId;

  Future<void> _pickCustom(BuildContext context, WidgetRef ref) async {
    final now = toIst(ref.read(clockProvider));
    final last = DateTime(now.year, now.month, now.day);
    final first = last.subtract(const Duration(days: 365));
    final current = ref.read(historySelectionProvider(roomId));
    DateTimeRange? initial;
    if (current.customFrom != null && current.customTo != null) {
      final a = toIst(current.customFrom!);
      final b = toIst(current.customTo!);
      initial = DateTimeRange(
        start: DateTime(a.year, a.month, a.day),
        end: DateTime(b.year, b.month, b.day),
      );
    }
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDateRange: initial,
      helpText: 'Choose days (up to one year back)',
      saveText: 'Show',
    );
    if (picked == null) return;
    DateTime noon(DateTime d) => DateTime.utc(d.year, d.month, d.day, 12);
    ref
        .read(historySelectionProvider(roomId).notifier)
        .selectCustom(noon(picked.start), noon(picked.end));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selection = ref.watch(historySelectionProvider(roomId));
    final notifier = ref.read(historySelectionProvider(roomId).notifier);
    final from = selection.customFrom;
    final to = selection.customTo;
    final customLabel =
        selection.range == HistoryRange.custom && from != null && to != null
        ? '${formatIstDayShort(from)} to ${formatIstDayShort(to)}'
        : 'Custom';
    return SizedBox(
      height: AppSpace.touch,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _ranges.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          if (i == _ranges.length) {
            return ChoicePill(
              label: customLabel,
              semanticLabel: 'Custom range, pick dates',
              selected: selection.range == HistoryRange.custom,
              onTap: () => _pickCustom(context, ref),
            );
          }
          final (range, label) = _ranges[i];
          return ChoicePill(
            label: label,
            selected: selection.range == range,
            onTap: () => notifier.select(range),
          );
        },
      ),
    );
  }
}
