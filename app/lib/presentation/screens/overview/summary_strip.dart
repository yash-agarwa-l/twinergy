import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/overview_provider.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';

typedef _Counts = (int, int, int, int, int);

class SummaryStrip extends ConsumerWidget {
  const SummaryStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(
      overviewProvider.select<_Counts?>((v) {
        final s = v.value?.summary;
        return s == null
            ? null
            : (
                s.occupied,
                s.vacant,
                s.unconfirmed,
                s.activeAlerts,
                s.devicesOffline,
              );
      }),
    );
    if (counts == null) return const SizedBox.shrink();
    final items = [
      _Item('Occupied', counts.$1),
      _Item('Vacant', counts.$2),
      _Item('Unconfirmed', counts.$3),
      _Item('Alerts', counts.$4, warn: counts.$4 > 0),
      _Item('Offline', counts.$5, warn: counts.$5 > 0, hint: 'devices offline'),
    ];
    return Semantics(
      container: true,
      label:
          'Summary. ${items.map((i) => '${i.value} ${i.hint ?? i.label.toLowerCase()}').join(', ')}',
      child: ExcludeSemantics(
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: LayoutBuilder(
            builder: (context, box) {
              final style = context.text.microMedium;
              final scaler = MediaQuery.textScalerOf(context);
              var widest = 0.0;
              for (final item in items) {
                final painter = TextPainter(
                  text: TextSpan(text: item.label, style: style),
                  textDirection: TextDirection.ltr,
                  textScaler: scaler,
                )..layout();
                if (painter.width > widest) widest = painter.width;
              }
              final oneRow = box.maxWidth / items.length >= widest + 6;
              if (oneRow) {
                return Row(
                  children: [for (final i in items) Expanded(child: _Cell(i))],
                );
              }
              final width = box.maxWidth / 3;
              return Wrap(
                runSpacing: 14,
                children: [
                  for (final i in items)
                    SizedBox(width: width, child: _Cell(i)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Item {
  const _Item(this.label, this.value, {this.warn = false, this.hint});

  final String label;
  final int value;
  final bool warn;
  final String? hint;
}

class _Cell extends StatelessWidget {
  const _Cell(this.item);

  final _Item item;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${item.value}',
          style: context.text.count.copyWith(
            color: item.warn ? tokens.high.fg : tokens.textStrong,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          item.label,
          style: context.text.microMedium,
          maxLines: 1,
          softWrap: false,
        ),
      ],
    );
  }
}
