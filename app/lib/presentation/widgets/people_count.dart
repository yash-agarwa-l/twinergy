import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/clock_provider.dart';
import '../../domain/entities/room_snapshot.dart';
import '../../domain/services/room_rules.dart';
import '../format/formatters.dart';
import '../format/labels.dart';
import '../theme/app_tokens.dart';

/// The door count, or the reason why there is none. An old number is greyed out, and a
/// counter that is not calibrated or faulty shows no number at all.
class PeopleCount extends ConsumerWidget {
  const PeopleCount({super.key, required this.room, this.large = false});

  final RoomSnapshot room;

  /// 60 px with "people inside"; otherwise the 24 px number for room tiles.
  final bool large;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final health = ref.watch(counterHealthProvider(room));
    final occupancy = room.occupancy;
    final note = counterNote(health);
    if (occupancy == null || !health.hasUsableCount) {
      return Text(note ?? 'No count', style: context.text.bodyMuted);
    }
    final count = occupancy.count;
    final caption = note ?? (count == 1 ? 'person inside' : 'people inside');
    return Semantics(
      label:
          '${peopleCount(count)} inside, an estimate${note == null ? '' : ', $note'}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Opacity(
            opacity: health == CounterHealth.ok ? 1 : 0.45,
            child: Text(
              '$count',
              style: large ? context.text.hero : context.text.count,
            ),
          ),
          if (large || note != null) ...[
            SizedBox(width: large ? 10 : 6),
            Flexible(
              child: Text(
                caption,
                style: large ? context.text.bodyMuted : context.text.secondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
