import 'package:flutter/material.dart';

import '../../../domain/entities/enums.dart';
import '../../../domain/entities/history.dart';
import '../../format/formatters.dart';
import '../../theme/app_tokens.dart';
import 'chart_scale.dart';

const double _left = 40;
const double _right = 28;
const double _top = 8;
const double _bottom = 30;

class ChartColors {
  const ChartColors(this.tokens);

  final AppTokens tokens;

  Color get co2 => tokens.brand;
  Color get people => tokens.gold;
}

/// On longer ranges the entry and exit marks would merge into a solid band.
bool showsCrossings(History history) =>
    history.to.difference(history.from) <= const Duration(hours: 6);

class ChartPainter extends CustomPainter {
  ChartPainter({
    required this.history,
    required this.tokens,
    required this.cursor,
    required this.textScale,
  }) : super(repaint: cursor);

  final History history;
  final AppTokens tokens;
  final ValueNotifier<double?> cursor;
  final TextScaler textScale;

  late final ValueAxis _co2 = co2Axis(history.points);
  late final ValueAxis _count = countAxis(history.points);

  Duration get _gapLimit {
    final seconds = (history.stepSeconds * 2.5).clamp(20, double.infinity);
    return Duration(milliseconds: (seconds * 1000).round());
  }

  Rect _plot(Size size) =>
      Rect.fromLTRB(_left, _top, size.width - _right, size.height - _bottom);

  double _x(Rect plot, DateTime t) {
    final span = history.to.difference(history.from).inMilliseconds;
    final f = span <= 0
        ? 0.0
        : t.difference(history.from).inMilliseconds / span;
    return plot.left + f.clamp(0.0, 1.0) * plot.width;
  }

  double _y(Rect plot, ValueAxis axis, num v) =>
      plot.bottom - axis.fraction(v).clamp(0.0, 1.0) * plot.height;

  TextPainter _text(String text, TextStyle style, {double? maxWidth}) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: textScale,
        maxLines: 1,
      )..layout(maxWidth: maxWidth ?? double.infinity);

  @override
  void paint(Canvas canvas, Size size) {
    final plot = _plot(size);
    _paintGrid(canvas, plot);
    _paintTimeAxis(canvas, plot, size);
    if (!history.hasData) {
      final p = _text('No data in this range', tokens.text.bodyMuted);
      p.paint(canvas, plot.center - Offset(p.width / 2, p.height / 2));
      return;
    }
    _paintPeople(canvas, plot);
    _paintCo2(canvas, plot);
    _paintEvents(canvas, plot);
    _paintCursor(canvas, plot);
  }

  void _paintGrid(Canvas canvas, Rect plot) {
    final line = Paint()
      ..color = tokens.hairline
      ..strokeWidth = 1;
    final labelStyle = tokens.text.micro;
    for (final tick in _co2.ticks) {
      final y = _y(plot, _co2, tick);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), line);
      final p = _text(tick.round().toString(), labelStyle);
      p.paint(canvas, Offset(plot.left - 6 - p.width, y - p.height / 2));
    }
    for (final tick in _count.ticks) {
      final p = _text(tick.round().toString(), labelStyle);
      p.paint(
        canvas,
        Offset(plot.right + 6, _y(plot, _count, tick) - p.height / 2),
      );
    }
  }

  void _paintTimeAxis(Canvas canvas, Rect plot, Size size) {
    final axis = Paint()
      ..color = tokens.border
      ..strokeWidth = 1;
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, axis);
    for (final tick in timeTicks(history.from, history.to)) {
      final x = _x(plot, tick.time);
      canvas.drawLine(Offset(x, plot.bottom), Offset(x, plot.bottom + 3), axis);
      final label = tick.dayLabel
          ? formatIstDayShort(tick.time)
          : formatIstTime(tick.time);
      final p = _text(label, tokens.text.micro);
      final dx = (x - p.width / 2).clamp(0.0, size.width - p.width);
      p.paint(canvas, Offset(dx, plot.bottom + 8));
    }
  }

  /// Runs of consecutive points that have a value, split at nulls and long gaps.
  List<List<HistoryPoint>> _segments(bool Function(HistoryPoint) has) {
    final segments = <List<HistoryPoint>>[];
    List<HistoryPoint>? current;
    HistoryPoint? previous;
    for (final p in history.points) {
      if (!has(p)) {
        current = null;
        previous = null;
        continue;
      }
      if (current == null ||
          previous == null ||
          p.t.difference(previous.t) > _gapLimit) {
        current = [];
        segments.add(current);
      }
      current.add(p);
      previous = p;
    }
    return segments;
  }

  void _paintCo2(Canvas canvas, Rect plot) {
    final paint = Paint()
      ..color = ChartColors(tokens).co2
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = paint.color;
    canvas.save();
    canvas.clipRect(plot.inflate(2));
    for (final segment in _segments((p) => p.co2 != null)) {
      final offsets = [
        for (final p in segment) Offset(_x(plot, p.t), _y(plot, _co2, p.co2!)),
      ];
      if (offsets.length == 1) {
        canvas.drawCircle(offsets.first, 2.5, dot);
        continue;
      }
      final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (final o in offsets.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  void _paintPeople(Canvas canvas, Rect plot) {
    final color = ChartColors(tokens).people;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.miter;
    final fill = Paint()..color = color.withValues(alpha: 0.14);
    final dot = Paint()..color = color;
    for (final segment in _segments((p) => p.count != null)) {
      final first = segment.first;
      final x0 = _x(plot, first.t);
      final y0 = _y(plot, _count, first.count!);
      if (segment.length == 1) {
        canvas.drawCircle(Offset(x0, y0), 2.5, dot);
        continue;
      }
      final line = Path()..moveTo(x0, y0);
      for (var i = 1; i < segment.length; i++) {
        final x = _x(plot, segment[i].t);
        line.lineTo(x, _y(plot, _count, segment[i - 1].count!));
        line.lineTo(x, _y(plot, _count, segment[i].count!));
      }
      final area = Path.from(line)
        ..lineTo(_x(plot, segment.last.t), plot.bottom)
        ..lineTo(x0, plot.bottom)
        ..close();
      canvas.drawPath(area, fill);
      canvas.drawPath(line, stroke);
    }
  }

  /// Entries point up, exits point down, both on the time axis.
  void _paintEvents(Canvas canvas, Rect plot) {
    if (!showsCrossings(history)) return;
    final paint = Paint()..color = tokens.textBody.withValues(alpha: 0.75);
    for (final e in history.events) {
      if (e.at.isBefore(history.from) || e.at.isAfter(history.to)) continue;
      final x = _x(plot, e.at);
      final y = plot.bottom - 1;
      final up = e.type == EventType.entry;
      if (!up && e.type != EventType.exit) continue;
      final path = Path()
        ..moveTo(x, up ? y - 7 : y)
        ..lineTo(x - 3.5, up ? y : y - 7)
        ..lineTo(x + 3.5, up ? y : y - 7)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  HistoryPoint? _nearest(double dx, Rect plot) {
    final span = history.to.difference(history.from).inMilliseconds;
    final f = ((dx - plot.left) / plot.width).clamp(0.0, 1.0);
    final t = history.from.add(Duration(milliseconds: (span * f).round()));
    HistoryPoint? best;
    var bestDistance = double.infinity;
    for (final p in history.points) {
      if (!p.hasData) continue;
      final d = p.t.difference(t).inMilliseconds.abs().toDouble();
      if (d < bestDistance) {
        best = p;
        bestDistance = d;
      }
    }
    return best;
  }

  void _paintCursor(Canvas canvas, Rect plot) {
    final dx = cursor.value;
    if (dx == null) return;
    final point = _nearest(dx, plot);
    if (point == null) return;
    final x = _x(plot, point.t);
    canvas.drawLine(
      Offset(x, plot.top),
      Offset(x, plot.bottom),
      Paint()
        ..color = tokens.textMuted
        ..strokeWidth = 1,
    );
    final colors = ChartColors(tokens);
    if (point.co2 != null) {
      _marker(canvas, Offset(x, _y(plot, _co2, point.co2!)), colors.co2);
    }
    if (point.count != null) {
      _marker(canvas, Offset(x, _y(plot, _count, point.count!)), colors.people);
    }
    _paintTooltip(canvas, plot, x, point);
  }

  void _marker(Canvas canvas, Offset at, Color color) {
    canvas.drawCircle(at, 5, Paint()..color = tokens.card);
    canvas.drawCircle(at, 3.5, Paint()..color = color);
  }

  void _paintTooltip(Canvas canvas, Rect plot, double x, HistoryPoint point) {
    final long =
        history.to.difference(history.from) > const Duration(hours: 24);
    final time = long
        ? formatIstDateTime(point.t)
        : formatIstTimeSeconds(point.t);
    final lines = [
      _text(
        time,
        tokens.text.secondaryMedium.copyWith(color: tokens.textStrong),
      ),
      _text(
        point.co2 == null ? 'CO2  no data' : 'CO2  ${formatCo2(point.co2!)}',
        tokens.text.secondary.copyWith(color: tokens.textBody),
      ),
      _text(
        point.count == null ? 'People  no data' : 'People  ${point.count}',
        tokens.text.secondary.copyWith(color: tokens.textBody),
      ),
    ];
    const pad = 8.0;
    final width =
        lines.map((l) => l.width).reduce((a, b) => a > b ? a : b) + pad * 2;
    final height = lines.fold<double>(0, (s, l) => s + l.height) + pad * 2 + 2;
    final onRight = x + 10 + width <= plot.right + _right;
    final left = onRight ? x + 10 : x - 10 - width;
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        left.clamp(0.0, double.infinity),
        plot.top + 4,
        width,
        height,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(box, Paint()..color = tokens.card);
    canvas.drawRRect(
      box,
      Paint()
        ..color = tokens.border
        ..style = PaintingStyle.stroke,
    );
    var y = box.top + pad;
    for (final l in lines) {
      l.paint(canvas, Offset(box.left + pad, y));
      y += l.height + 1;
    }
  }

  @override
  bool shouldRepaint(ChartPainter old) =>
      old.history != history ||
      old.tokens != tokens ||
      old.textScale != textScale;
}
