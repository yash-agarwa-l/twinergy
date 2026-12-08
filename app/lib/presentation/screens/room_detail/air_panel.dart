import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/clock_provider.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/room_snapshot.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/co2_band_tag.dart';
import '../../widgets/freshness_label.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/section_header.dart';

class AirPanel extends ConsumerWidget {
  const AirPanel({super.key, required this.room});

  final RoomSnapshot room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final air = room.air;
    final dimmed = ref.watch(roomFreshnessProvider(room)) != Freshness.live;
    final tokens = context.tokens;
    final noData = room.hasAirNode
        ? 'Waiting for first reading'
        : 'No sensor fitted';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Air'),
        const SizedBox(height: AppSpace.header),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: air == null
              ? Text(noData, style: context.text.bodyMuted)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Opacity(
                      opacity: air.freshness == Freshness.live && !dimmed
                          ? 1
                          : 0.5,
                      child: Semantics(
                        label:
                            'CO2 ${formatCo2(air.co2Ppm)}, ${co2BandLabel(air.co2Band)}, ${trendLabel(air.co2Trend)}',
                        excludeSemantics: true,
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '${air.co2Ppm}',
                                  style: context.text.hero.copyWith(
                                    fontSize: 44,
                                    color: tokens.band(air.co2Band).fg,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text('ppm CO2', style: context.text.bodyMuted),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  trendIcon(air.co2Trend),
                                  size: 18,
                                  color: tokens.textBody,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  trendLabel(air.co2Trend),
                                  style: context.text.bodyStrong,
                                ),
                              ],
                            ),
                            Co2BandTag(band: air.co2Band),
                          ],
                        ),
                      ),
                    ),
                    if (air.outOfRange) ...[
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            SolarIconsOutline.dangerTriangle,
                            size: 16,
                            color: tokens.elevated.fg,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Check sensor: CO2 is outside 400 to 5,000 ppm',
                              style: context.text.secondaryMedium.copyWith(
                                color: tokens.elevated.fg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: MetricTile(
                              label: 'Temperature',
                              icon: SolarIconsOutline.thermometer,
                              value: air.temperatureC.toStringAsFixed(1),
                              unit: '°C',
                              dimmed: dimmed,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: MetricTile(
                              label: 'Humidity',
                              icon: SolarIconsOutline.waterdrop,
                              value: '${air.humidityPct.round()}',
                              unit: '%',
                              dimmed: dimmed,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    FreshnessLabel(
                      updatedAt: air.updatedAt,
                      thresholds: room.thresholds,
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// "Needs fresh air" once CO2 has been above the high limit for 10 minutes.
class VentilationHint extends ConsumerWidget {
  const VentilationHint({super.key, required this.room});

  final RoomSnapshot room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final since = room.air?.highSince;
    if (since == null) return const SizedBox.shrink();
    final minutes = ref.watch(
      clockProvider.select((now) => now.difference(since).inMinutes),
    );
    final freshness = ref.watch(roomFreshnessProvider(room));
    if (minutes < 10 || freshness == Freshness.offline) {
      return const SizedBox.shrink();
    }
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tokens.high.fill,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: tokens.high.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(SolarIconsOutline.wind, size: 20, color: tokens.high.fg),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Needs fresh air',
                      style: context.text.bodyStrong.copyWith(
                        color: tokens.high.fg,
                      ),
                    ),
                    Text(
                      'CO2 has been high for ${formatDuration(Duration(minutes: minutes))}. Open a window or check ventilation.',
                      style: context.text.body,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
