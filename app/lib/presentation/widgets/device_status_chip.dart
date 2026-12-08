import 'package:flutter/material.dart';

import '../../domain/entities/enums.dart';
import '../format/labels.dart';
import '../theme/app_tokens.dart';

class DeviceStatusChip extends StatelessWidget {
  const DeviceStatusChip({super.key, required this.status});

  final DeviceStatus status;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final (fg, fill, border) = switch (status) {
      DeviceStatus.online => (
        tokens.good.fg,
        tokens.good.fill,
        tokens.good.border,
      ),
      DeviceStatus.stale => (
        tokens.elevated.fg,
        tokens.elevated.fill,
        tokens.elevated.border,
      ),
      DeviceStatus.offline => (
        tokens.textMuted,
        tokens.neutralFill,
        tokens.border,
      ),
      DeviceStatus.faulty => (
        tokens.high.fg,
        tokens.high.fill,
        tokens.high.border,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        deviceStatusLabel(status),
        style: context.text.microMedium.copyWith(color: fg),
      ),
    );
  }
}
