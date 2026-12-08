import 'package:flutter/material.dart';

import '../../domain/entities/history.dart';
import '../theme/app_tokens.dart';

/// Small bars of the people count over the last hour, for the hero card. Pass the live
/// 60-minute history. Empty buckets stay empty, so gaps in data are visible.
class OccupancyBars extends StatelessWidget {
  const OccupancyBars({
    super.key,
    required this.history,
    this.bars = 30,
    this.height = 32,
  });

  final History history;
  final int bars;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final values = _buckets();
    final peak = values.whereType<int>().fold(0, (a, b) => a > b ? a : b);
    return Semantics(
      label: peak == 0
          ? 'Nobody in the room during the last hour'
          : 'People in the room during the last hour, up to $peak',
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: CustomPaint(
            size: Size.infinite,
            painter: _BarsPainter(values, peak, tokens.brand, tokens.hairline),
          ),
        ),
      ),
    );
  }

  List<int?> _buckets() {
    final span = history.to.difference(history.from).inMilliseconds;
    final result = List<int?>.filled(bars, null);
    if (span <= 0) return result;
    for (final p in history.points) {
      final count = p.count;
      if (count == null) continue;
      final i = ((p.t.difference(history.from).inMilliseconds / span) * bars)
          .floor();
      if (i < 0 || i >= bars) continue;
      final old = result[i];
      if (old == null || count > old) result[i] = count;
    }
    return result;
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.values, this.peak, this.color, this.empty);

  final List<int?> values;
  final int peak;
  final Color color;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / values.length;
    final width = slot * 0.62;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      final x = i * slot + (slot - width) / 2;
      final h = v == null
          ? 0.0
          : (v == 0 ? 2.0 : 4 + (size.height - 4) * v / peak);
      final paint = Paint()..color = v == 0 ? empty : color;
      if (v == null) continue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - h, width, h),
          const Radius.circular(1.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.values != values || old.color != color;
}
