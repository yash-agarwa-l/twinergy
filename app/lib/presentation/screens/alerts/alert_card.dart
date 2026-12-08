import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/clock_provider.dart';
import '../../../domain/entities/alert.dart';
import '../../../domain/entities/enums.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../router/routes.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/buttons.dart';
import 'acknowledge_flow.dart';

class AlertCard extends ConsumerStatefulWidget {
  const AlertCard({super.key, required this.alert});

  final Alert alert;

  @override
  ConsumerState<AlertCard> createState() => _AlertCardState();
}

class _AlertCardState extends ConsumerState<AlertCard> {
  bool _busy = false;

  Future<void> _acknowledge() async {
    setState(() => _busy = true);
    await acknowledgeAlert(context, ref, widget.alert);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final alert = widget.alert;
    final tokens = context.tokens;
    final roomId = alert.roomId;
    final colors = alert.isActive
        ? (alert.type == AlertType.co2High ? tokens.high : tokens.elevated)
        : null;
    return AppCard(
      onTap: roomId == null ? null : () => context.push(Routes.room(roomId)),
      semanticLabel: _semantics(alert),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors?.fill ?? tokens.neutralFill,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors?.border ?? tokens.border),
                ),
                child: Icon(
                  alertIcon(alert.type),
                  size: 20,
                  color: colors?.fg ?? tokens.textMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alertTitle(alert.type),
                      style: context.text.bodyStrong,
                    ),
                    if (alertSubtitle(alert).isNotEmpty)
                      Text(
                        alertSubtitle(alert),
                        style: context.text.secondaryMedium,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusTag(alert: alert),
            ],
          ),
          const SizedBox(height: 10),
          Text(alert.message, style: context.text.body),
          const SizedBox(height: 10),
          _TimeLine(alert: alert),
          if (alert.isAcknowledged) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  SolarIconsOutline.checkCircle,
                  size: 16,
                  color: tokens.good.fg,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Acknowledged by ${alert.acknowledgedBy ?? 'someone'}'
                    '${alert.acknowledgedAt == null ? '' : ' at ${formatIstDateTime(alert.acknowledgedAt!)}'}',
                    style: context.text.secondary.copyWith(
                      color: tokens.good.fg,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (alert.isActive) ...[
            const SizedBox(height: 12),
            QuietButton(
              label: 'Acknowledge',
              icon: SolarIconsOutline.checkCircle,
              onPressed: _busy ? null : _acknowledge,
            ),
          ],
        ],
      ),
    );
  }

  String _semantics(Alert alert) =>
      '${alertTitle(alert.type)}, ${alertSubtitle(alert)}. ${alert.message}. '
      '${alert.isActive ? 'Active' : 'Ended'}'
      '${alert.isAcknowledged ? ', acknowledged by ${alert.acknowledgedBy}' : ''}';
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.alert});

  final Alert alert;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final (text, fg, fill, border) = alert.isActive
        ? (
            'Active',
            tokens.elevated.fg,
            tokens.elevated.fill,
            tokens.elevated.border,
          )
        : ('Ended', tokens.textMuted, tokens.neutralFill, tokens.border);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(text, style: context.text.microMedium.copyWith(color: fg)),
    );
  }
}

/// Only this line watches the clock, so the card does not rebuild every second.
class _TimeLine extends ConsumerWidget {
  const _TimeLine({required this.alert});

  final Alert alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final started = 'Started ${formatIstDateTime(alert.startedAt)}';
    if (!alert.isActive) {
      final lasted = formatDuration(alert.durationAt(alert.endedAt!));
      return Text('$started • lasted $lasted', style: context.text.secondary);
    }
    final now = ref.watch(clockProvider);
    return Text(
      '$started • running ${formatDuration(alert.durationAt(now))}',
      style: context.text.secondary,
    );
  }
}
