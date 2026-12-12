import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../application/alerts_provider.dart';
import '../../../application/live_rooms_provider.dart';
import '../../../application/overview_provider.dart';
import '../../../domain/entities/enums.dart';
import '../../router/routes.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/error_state.dart';
import '../../widgets/breakpoints.dart';
import '../../widgets/page_scaffold.dart';
import '../../widgets/skeleton.dart';
import 'active_alerts.dart';
import 'hero_card.dart';
import 'room_filters.dart';
import 'room_tile.dart';
import 'rooms_list.dart';
import 'summary_strip.dart';

enum _Status { loading, error, empty, ready }

class OverviewScreen extends ConsumerWidget {
  const OverviewScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(alertsProvider(AlertStatus.active));
    await ref.read(liveRoomsProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(
      overviewProvider.select(
        (v) => v.hasValue
            ? (v.requireValue.totalRooms == 0 ? _Status.empty : _Status.ready)
            : v.hasError
            ? _Status.error
            : _Status.loading,
      ),
    );
    Future<void> refresh() => _refresh(ref);
    // The side navigation already shows the wordmark.
    final title = Breakpoints.hasSidebar(context) ? 'Overview' : null;
    const width = AppSpace.wideMaxWidth;
    switch (status) {
      case _Status.loading:
        return PageScaffold(
          title: title,
          maxWidth: width,
          children: const [LoadingSkeleton(cards: 4)],
        );
      case _Status.error:
        return PageScaffold(
          title: title,
          maxWidth: width,
          onRefresh: refresh,
          children: [
            ErrorState.fromError(
              ref.read(overviewProvider).error!,
              onRetry: refresh,
            ),
          ],
        );
      case _Status.empty:
        return PageScaffold(
          title: title,
          maxWidth: width,
          onRefresh: refresh,
          children: [
            NoRoomsState(onOpenDevices: () => context.go(Routes.devices)),
          ],
        );
      case _Status.ready:
        return PageScaffold(
          title: title,
          maxWidth: width,
          onRefresh: refresh,
          slivers: [
            const SliverToBoxAdapter(child: ActiveAlertsSection()),
            const SliverToBoxAdapter(child: SummaryStrip()),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpace.section)),
            const SliverToBoxAdapter(child: FocusRoomSection()),
            const SliverToBoxAdapter(child: RoomsHeader()),
            RoomsSliver(buildTile: (id) => RoomTile(roomId: id)),
          ],
        );
    }
  }
}
