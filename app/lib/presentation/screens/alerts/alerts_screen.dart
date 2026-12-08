import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/alerts_provider.dart';
import '../../../domain/entities/enums.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/async_view.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/page_scaffold.dart';
import '../../widgets/segmented_switch.dart';
import 'alert_card.dart';

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  AlertStatus _status = AlertStatus.active;

  @override
  Widget build(BuildContext context) {
    final provider = alertsProvider(_status);
    final value = ref.watch(provider);
    return PageScaffold(
      onRefresh: () => ref.refresh(provider.future),
      children: [
        SegmentedSwitch<AlertStatus>(
          options: const [
            (AlertStatus.active, 'Active'),
            (AlertStatus.past, 'Past'),
          ],
          value: _status,
          onChanged: (status) => setState(() => _status = status),
        ),
        const SizedBox(height: AppSpace.header),
        AsyncView(
          value: value,
          onRetry: () => ref.invalidate(provider),
          data: (alerts) {
            if (alerts.isEmpty) return _Empty(status: _status);
            return Column(
              children: [
                for (final alert in alerts) ...[
                  AlertCard(key: ValueKey(alert.id), alert: alert),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.status});

  final AlertStatus status;

  @override
  Widget build(BuildContext context) => status == AlertStatus.active
      ? const EmptyState(
          icon: SolarIconsOutline.checkCircle,
          title: 'All clear',
          message:
              'No active alerts. Rooms and devices are behaving, and anything that needs attention will show up here.',
        )
      : const EmptyState(
          icon: SolarIconsOutline.history,
          title: 'No past alerts',
          message: 'Alerts that have ended are kept here for reference.',
        );
}
