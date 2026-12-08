import 'package:flutter/material.dart';

import '../../../domain/entities/history.dart';
import '../../format/formatters.dart';
import '../../theme/app_tokens.dart';
import 'chart_painter.dart';

/// CO2 as a line on the left axis, people as a step line on the right integer axis, entry and
/// exit marks on the time axis. Gaps in the data stay gaps. Touch or hover shows a crosshair
/// with a tooltip. Both the live and the history screen use it.
class RoomChart extends StatefulWidget {
  const RoomChart({super.key, required this.history, this.height = 240});

  final History history;
  final double height;

  @override
  State<RoomChart> createState() => _RoomChartState();
}

class _RoomChartState extends State<RoomChart> {
  final _cursor = ValueNotifier<double?>(null);

  @override
  void dispose() {
    _cursor.dispose();
    super.dispose();
  }

  void _touch(double dx) {
    final current = _cursor.value;
    _cursor.value = current != null && (current - dx).abs() < 6 ? null : dx;
  }

  String get _summary {
    final h = widget.history;
    final range =
        'from ${formatIstDateTime(h.from)} to ${formatIstDateTime(h.to)}';
    if (!h.hasData) {
      return 'Chart of CO2 and people count $range. No data in this range.';
    }
    final co2 = co2Range(h);
    final people = [for (final p in h.points) ?p.count];
    final parts = [
      'Chart of CO2 and people count $range.',
      if (co2 != null) 'CO2 between ${co2.$1} and ${co2.$2} ppm.',
      if (people.isNotEmpty)
        'Up to ${peopleCount(people.reduce((a, b) => a > b ? a : b))}.',
    ];
    return parts.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: _summary,
          image: true,
          child: ExcludeSemantics(
            child: SizedBox(
              height: widget.height,
              child: MouseRegion(
                onHover: (e) => _cursor.value = e.localPosition.dx,
                onExit: (_) => _cursor.value = null,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _touch(d.localPosition.dx),
                  onHorizontalDragStart: (d) =>
                      _cursor.value = d.localPosition.dx,
                  onHorizontalDragUpdate: (d) =>
                      _cursor.value = d.localPosition.dx,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: ChartPainter(
                      history: widget.history,
                      tokens: tokens,
                      cursor: _cursor,
                      textScale: MediaQuery.textScalerOf(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ChartLegend(crossings: showsCrossings(widget.history)),
      ],
    );
  }
}

/// Lowest and highest CO2 value of the series, or null without any.
(int, int)? co2Range(History h) {
  final values = [for (final p in h.points) ?p.co2];
  if (values.isEmpty) return null;
  return (
    values.reduce((a, b) => a < b ? a : b),
    values.reduce((a, b) => a > b ? a : b),
  );
}

class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.crossings});

  final bool crossings;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = ChartColors(tokens);
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        _LegendItem(
          label: 'CO2 (ppm, left)',
          mark: _Mark.line,
          color: colors.co2,
        ),
        _LegendItem(
          label: 'People (right)',
          mark: _Mark.steps,
          color: colors.people,
        ),
        if (crossings) ...[
          _LegendItem(label: 'Entry', mark: _Mark.up, color: tokens.textBody),
          _LegendItem(label: 'Exit', mark: _Mark.down, color: tokens.textBody),
        ],
      ],
    );
  }
}

enum _Mark { line, steps, up, down }

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    required this.mark,
    required this.color,
  });

  final String label;
  final _Mark mark;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomPaint(size: const Size(18, 10), painter: _MarkPainter(mark, color)),
      const SizedBox(width: 6),
      Text(label, style: context.text.secondary),
    ],
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.mark, this.color);

  final _Mark mark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    switch (mark) {
      case _Mark.line:
        canvas.drawLine(
          Offset(0, size.height / 2),
          Offset(size.width, size.height / 2),
          stroke,
        );
      case _Mark.steps:
        canvas.drawPath(
          Path()
            ..moveTo(0, size.height)
            ..lineTo(6, size.height)
            ..lineTo(6, 0)
            ..lineTo(12, 0)
            ..lineTo(12, size.height / 2)
            ..lineTo(size.width, size.height / 2),
          stroke,
        );
      case _Mark.up || _Mark.down:
        final up = mark == _Mark.up;
        final cx = size.width / 2;
        canvas.drawPath(
          Path()
            ..moveTo(cx, up ? 0 : size.height)
            ..lineTo(cx - 4, up ? size.height : 0)
            ..lineTo(cx + 4, up ? size.height : 0)
            ..close(),
          Paint()..color = color,
        );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.mark != mark || old.color != color;
}
