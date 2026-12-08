import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/alerts_provider.dart';
import '../../../application/clock_provider.dart';
import '../../../domain/entities/alert.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/failure.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../router/routes.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/buttons.dart';
import '../../widgets/section_header.dart';

class ActiveAlertsSection extends ConsumerWidget {
  const ActiveAlertsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsProvider(AlertStatus.active)).value;
    if (alerts == null || alerts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader('Active alerts'),
          const SizedBox(height: AppSpace.header),
          for (final alert in alerts.take(2)) ...[
            AlertCard(alert: alert),
            const SizedBox(height: 12),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.go(Routes.alerts),
              style: TextButton.styleFrom(
                minimumSize: const Size(AppSpace.touch, AppSpace.touch),
                foregroundColor: context.tokens.brand,
                textStyle: context.text.bodyStrong,
              ),
              child: Text(
                alerts.length > 2
                    ? 'View all ${alerts.length} alerts'
                    : 'View all alerts',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
    try {
      await ref.read(alertActionsProvider).acknowledge(widget.alert);
    } on Failure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final alert = widget.alert;
    final roomId = alert.roomId;
    final subtitle = alertSubtitle(alert);
    return AppCard(
      semanticLabel:
          '${alertTitle(alert.type)}${subtitle.isEmpty ? '' : ', $subtitle'}. ${alert.message}',
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tokens.high.fill,
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.high.border),
                ),
                child: Icon(
                  alertIcon(alert.type),
                  size: 18,
                  color: tokens.high.fg,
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
                    if (subtitle.isNotEmpty)
                      Text(subtitle, style: context.text.secondary),
                    const SizedBox(height: 6),
                    Text(alert.message, style: context.text.body),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (alert.isAcknowledged)
                _AcknowledgedNote(alert: alert)
              else
                PrimaryButton(
                  label: 'Acknowledge',
                  loading: _busy,
                  onPressed: _acknowledge,
                ),
              if (roomId != null)
                QuietButton(
                  label: 'View room',
                  onPressed: () => context.push(Routes.room(roomId)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AcknowledgedNote extends ConsumerWidget {
  const _AcknowledgedNote({required this.alert});

  final Alert alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final by = alert.acknowledgedBy;
    final at = alert.acknowledgedAt;
    final since = at == null
        ? ''
        : ' ${relativeTime(at, ref.watch(clockProvider))}';
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpace.touch),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            SolarIconsOutline.checkCircle,
            size: 18,
            color: context.tokens.good.fg,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              by == null || by.isEmpty
                  ? 'Acknowledged$since'
                  : 'Acknowledged by $by$since',
              style: context.text.secondaryMedium,
            ),
          ),
        ],
      ),
    );
  }
}
