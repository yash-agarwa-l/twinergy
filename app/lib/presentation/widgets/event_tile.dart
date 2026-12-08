import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/clock_provider.dart';
import '../../domain/entities/room_event.dart';
import '../format/formatters.dart';
import '../format/labels.dart';
import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';

/// One row of the event log: icon, a sentence and the time since.
class EventTile extends ConsumerWidget {
  const EventTile({super.key, required this.event});

  final RoomEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final sentence = eventSentence(event);
    final time = relativeTime(event.at, ref.watch(clockProvider));
    return Semantics(
      label: '$sentence, $time',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpace.touch),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: tokens.neutralFill,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  eventIcon(event.type),
                  size: 16,
                  color: tokens.textBody,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(sentence, style: context.text.body)),
              const SizedBox(width: 12),
              Text(time, style: context.text.secondary),
            ],
          ),
        ),
      ),
    );
  }
}
