import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/history_provider.dart';
import '../../../domain/entities/heatmap.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/async_view.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weeks = 4;
const _labelWidth = 34.0;
const _topLabels = 18.0;
const _rowHeight = 26.0;
const _gap = 2.0;

class HeatmapSection extends ConsumerWidget {
  const HeatmapSection({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = (roomId: roomId, days: _weeks * 7);
    final value = ref.watch(heatmapProvider(query));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Usual occupancy'),
        const SizedBox(height: AppSpace.header),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: AsyncView(
            value: value,
            onRetry: () => ref.invalidate(heatmapProvider(query)),
            loading: const SkeletonBox(height: 200, radius: 12),
            data: (map) => map.hasData
                ? _HeatmapBody(map: map)
                : Text(
                    'No occupancy data for the last $_weeks weeks yet.',
                    style: context.text.bodyMuted,
                  ),
          ),
        ),
      ],
    );
  }
}

class _HeatmapBody extends StatefulWidget {
  const _HeatmapBody({required this.map});

  final Heatmap map;

  @override
  State<_HeatmapBody> createState() => _HeatmapBodyState();
}

class _HeatmapBodyState extends State<_HeatmapBody> {
  (int, int)? _selected;

  String _readout() {
    final s = _selected;
    if (s == null) return 'Tap a cell to read its value.';
    final (row, col) = s;
    final end = (col + 1) % 24;
    final when =
        '${_days[row]} ${col.toString().padLeft(2, '0')}:00 to ${end.toString().padLeft(2, '0')}:00';
    final v = widget.map.cells[row][col];
    if (v == null) return '$when: no data';
    return '$when: ${v.toStringAsFixed(1)} ${v == 1 ? 'person' : 'people'} on average';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final max = widget.map.max ?? 0;
    final textScale = MediaQuery.textScalerOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Average people by weekday and hour (IST), last $_weeks weeks.',
          style: context.text.secondary,
        ),
        const SizedBox(height: 12),
        Semantics(
          label:
              'Heatmap of average people by weekday and hour. Busiest cell averages ${max.toStringAsFixed(1)} people.',
          image: true,
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, box) {
                final cell = (box.maxWidth - _labelWidth) / 24;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) {
                    final col = ((d.localPosition.dx - _labelWidth) / cell)
                        .floor();
                    final row =
                        ((d.localPosition.dy - _topLabels) /
                                (_rowHeight + _gap))
                            .floor();
                    if (col < 0 || col > 23 || row < 0 || row > 6) {
                      return;
                    }
                    setState(() => _selected = (row, col));
                  },
                  child: CustomPaint(
                    size: Size(
                      box.maxWidth,
                      _topLabels + 7 * (_rowHeight + _gap),
                    ),
                    painter: _HeatPainter(
                      cells: widget.map.cells,
                      max: max,
                      selected: _selected,
                      tokens: tokens,
                      textScale: textScale,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(_readout(), style: context.text.bodyStrong),
        ),
        const SizedBox(height: 12),
        _Legend(max: max),
      ],
    );
  }
}

Color _fill(AppTokens tokens, double t) =>
    tokens.brand.withValues(alpha: 0.14 + 0.86 * t.clamp(0.0, 1.0));

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.cells,
    required this.max,
    required this.selected,
    required this.tokens,
    required this.textScale,
  });

  final List<List<double?>> cells;
  final double max;
  final (int, int)? selected;
  final AppTokens tokens;
  final TextScaler textScale;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = (size.width - _labelWidth) / 24;
    for (var h = 0; h < 24; h += 6) {
      _text(
        canvas,
        h.toString().padLeft(2, '0'),
        Offset(_labelWidth + h * cell, 0),
      );
    }
    for (var r = 0; r < 7; r++) {
      final y = _topLabels + r * (_rowHeight + _gap);
      _text(canvas, _days[r], Offset(0, y + 5));
      for (var c = 0; c < 24; c++) {
        final rect = Rect.fromLTWH(
          _labelWidth + c * cell + 0.5,
          y,
          cell - 1,
          _rowHeight,
        );
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(2));
        final v = cells[r][c];
        if (v == null) {
          canvas.drawRRect(
            rrect.deflate(0.5),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = tokens.textMuted.withValues(alpha: 0.35),
          );
        } else if (v == 0 || max == 0) {
          canvas.drawRRect(
            rrect,
            Paint()..color = tokens.brand.withValues(alpha: 0.06),
          );
        } else {
          canvas.drawRRect(rrect, Paint()..color = _fill(tokens, v / max));
        }
      }
    }
    final s = selected;
    if (s != null) {
      final rect = Rect.fromLTWH(
        _labelWidth + s.$2 * cell,
        _topLabels + s.$1 * (_rowHeight + _gap) - 1,
        cell,
        _rowHeight + 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = tokens.textStrong,
      );
    }
  }

  void _text(Canvas canvas, String text, Offset at) {
    TextPainter(
        text: TextSpan(text: text, style: tokens.text.micro),
        textDirection: TextDirection.ltr,
        textScaler: textScale,
      )
      ..layout()
      ..paint(canvas, at);
  }

  @override
  bool shouldRepaint(_HeatPainter old) =>
      old.cells != cells ||
      old.selected != selected ||
      old.tokens != tokens ||
      old.max != max;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.max});

  final double max;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    Widget swatch(Color fill, {bool outline = false}) => Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: outline ? null : fill,
        borderRadius: BorderRadius.circular(3),
        border: outline
            ? Border.all(color: tokens.textMuted.withValues(alpha: 0.35))
            : null,
      ),
    );
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            swatch(tokens.card, outline: true),
            const SizedBox(width: 6),
            Text('No data', style: context.text.secondary),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            swatch(tokens.brand.withValues(alpha: 0.06)),
            const SizedBox(width: 6),
            Text('Empty', style: context.text.secondary),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Few', style: context.text.secondary),
            const SizedBox(width: 6),
            Container(
              width: 72,
              height: 12,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                gradient: LinearGradient(
                  colors: [_fill(tokens, 0), _fill(tokens, 1)],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              max == 0 ? 'Many' : '${max.toStringAsFixed(1)} avg',
              style: context.text.secondary,
            ),
          ],
        ),
      ],
    );
  }
}
