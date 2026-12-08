import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../domain/entities/device.dart';
import '../../../domain/entities/enums.dart';
import '../../theme/app_tokens.dart';

/// Warnings that sit under the title: a doubtful calibration and weak restart detection.
class DeviceWarnings extends StatelessWidget {
  const DeviceWarnings({super.key, required this.device});

  final Device device;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (device.status == DeviceStatus.faulty)
          _Note(
            colors: tokens.high,
            icon: SolarIconsOutline.dangerTriangle,
            title: 'Sensor not working',
            text:
                'The device is sending data, but its sensor did not start. '
                'The room relies on its other sensor until this is fixed.',
          ),
        if (device.calibrationSuspect)
          _Note(
            colors: tokens.elevated,
            icon: SolarIconsOutline.tuning,
            title: 'Calibration may be wrong',
            text:
                'The counter learned its empty doorway while CO2 was rising, so '
                'someone may have been standing in it. Counts can be missed or '
                'invented. Restart the counter with the doorway clear.',
          ),
        if (device.type == DeviceType.counter &&
            device.restartDetection == RestartDetection.weak)
          _Note(
            colors: tokens.elevated,
            icon: SolarIconsOutline.restart,
            title: 'Restarts can be missed',
            text:
                'This counter is read by the server and does not report how '
                'long it has been running. A restart is only noticed when its '
                'counts drop, so one that is followed by quick crossings can '
                'go unseen and the room count may drift. Counters that push '
                'their own data do not have this problem.',
          ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    required this.colors,
    required this.icon,
    required this.title,
    required this.text,
  });

  final BandColors colors;
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Semantics(
      container: true,
      label: '$title. $text',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: colors.fg),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.text.bodyStrong.copyWith(color: colors.fg),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    text,
                    style: context.text.body.copyWith(color: colors.fg),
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
