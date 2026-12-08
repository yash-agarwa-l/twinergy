import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/events_provider.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/async_view.dart';
import '../../widgets/buttons.dart';
import '../../widgets/event_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton.dart';

const _pageSize = 15;

class EventLog extends ConsumerStatefulWidget {
  const EventLog({super.key, required this.roomId});

  final String roomId;

  @override
  ConsumerState<EventLog> createState() => _EventLogState();
}

class _EventLogState extends ConsumerState<EventLog> {
  int _shown = _pageSize;

  Future<void> _more(RoomEventsState state) async {
    final next = _shown + _pageSize;
    setState(() => _shown = next);
    if (state.events.length < next && state.hasMore) {
      await ref.read(roomEventsProvider(widget.roomId).notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(roomEventsProvider(widget.roomId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Event log'),
        const SizedBox(height: AppSpace.header),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: AsyncView(
            value: value,
            onRetry: () => ref.invalidate(roomEventsProvider(widget.roomId)),
            loading: const SkeletonBox(height: 120, radius: 12),
            data: (state) =>
                _Body(state: state, shown: _shown, onMore: () => _more(state)),
          ),
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state, required this.shown, required this.onMore});

  final RoomEventsState state;
  final int shown;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final events = state.events;
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text('No events yet', style: context.text.bodyMuted),
      );
    }
    final visible = events.take(shown).toList();
    final more = events.length > shown || state.hasMore;
    final failure = state.loadMoreError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < visible.length; i++) ...[
          if (i > 0) Divider(height: 1, color: context.tokens.hairline),
          EventTile(event: visible[i]),
        ],
        if (failure != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              failure.message,
              style: context.text.secondary.copyWith(
                color: context.tokens.high.fg,
              ),
            ),
          ),
        if (more)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: QuietButton(
                label: state.loadingMore ? 'Loading' : 'Load more',
                onPressed: state.loadingMore ? null : onMore,
              ),
            ),
          ),
      ],
    );
  }
}
