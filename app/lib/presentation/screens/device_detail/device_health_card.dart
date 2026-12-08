import 'package:flutter/material.dart';

import '../../../domain/entities/device.dart';
import '../../../domain/entities/enums.dart';
import '../../format/formatters.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../devices/live_device_text.dart';
import 'detail_row.dart';

/// Word for a Wi-Fi signal strength in dBm.
String wifiWord(int rssi) {
  if (rssi >= -55) return 'Excellent';
  if (rssi >= -65) return 'Good';
  if (rssi >= -75) return 'Fair';
  return 'Weak';
}

class DeviceHealthCard extends StatelessWidget {
  const DeviceHealthCard({super.key, required this.device});

  final Device device;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final rows = <(String, Widget)>[
      (
        'Last seen',
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            LiveLastSeen(
              lastSeen: device.lastSeen,
              style: context.text.bodyStrong,
            ),
            if (device.lastSeen != null)
              Text(
                formatIstDateTime(device.lastSeen!),
                style: context.text.secondary,
              ),
          ],
        ),
      ),
      (
        'Uptime',
        RowText(
          device.uptimeMs == null
              ? 'Not reported'
              : formatDuration(Duration(milliseconds: device.uptimeMs!)),
        ),
      ),
      ('Restarts, last 24 h', RowText('${device.restarts24h}')),
      (
        'Wi-Fi signal',
        RowText(
          device.rssi == null
              ? 'Not reported'
              : '${wifiWord(device.rssi!)}, ${device.rssi} dBm',
        ),
      ),
      ('Firmware', RowText(device.firmware ?? 'Not reported')),
      if (device.type == DeviceType.air)
        (
          'Time sync',
          switch (device.timeSynced) {
            true => const RowText('Synced'),
            false => RowText('Not synced', color: tokens.elevated.fg),
            null => const RowText('Unknown'),
          },
        ),
      if (device.type == DeviceType.counter) ...[
        (
          'Sensor',
          switch (device.sensorReady) {
            true => const RowText('Ready'),
            false => RowText('Not ready', color: tokens.high.fg),
            null => const RowText('Unknown'),
          },
        ),
        (
          'Calibration',
          switch (device.baselineReady) {
            true => RowText(
              device.calibrationSuspect ? 'Done, may be wrong' : 'Calibrated',
              color: device.calibrationSuspect ? tokens.elevated.fg : null,
            ),
            false => RowText('Not calibrated', color: tokens.elevated.fg),
            null => const RowText('Unknown'),
          },
        ),
      ],
    ];
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            DetailRow(label: rows[i].$1, value: rows[i].$2, first: i == 0),
        ],
      ),
    );
  }
}
