import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/overview_provider.dart';
import '../../../domain/services/room_rules.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/section_header.dart';

String filterLabel(RoomFilter f) => switch (f) {
  RoomFilter.all => 'All',
  RoomFilter.occupied => 'Occupied',
  RoomFilter.vacant => 'Vacant',
  RoomFilter.unconfirmed => 'Unconfirmed',
  RoomFilter.alert => 'Alerts',
  RoomFilter.offline => 'Offline',
};

String sortLabel(RoomSort s) => switch (s) {
  RoomSort.name => 'Name',
  RoomSort.co2 => 'CO2',
  RoomSort.count => 'People',
};

class RoomsHeader extends ConsumerWidget {
  const RoomsHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Rooms', trailing: _SortMenu()),
        const SizedBox(height: 4),
        const _FilterChips(),
      ],
    );
  }
}

class _SortMenu extends ConsumerWidget {
  const _SortMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(roomSortProvider);
    final tokens = context.tokens;
    return PopupMenuButton<RoomSort>(
      tooltip: 'Sort rooms',
      initialValue: sort,
      onSelected: ref.read(roomSortProvider.notifier).set,
      color: tokens.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: tokens.border),
      ),
      itemBuilder: (_) => [
        for (final s in RoomSort.values)
          PopupMenuItem(
            value: s,
            height: AppSpace.touch,
            child: Text(
              s == RoomSort.name ? 'Sort by name' : 'Sort by ${sortLabel(s)}',
              style: context.text.body,
            ),
          ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpace.touch),
        child: Semantics(
          label: 'Sort rooms, currently by ${sortLabel(sort)}',
          excludeSemantics: true,
          button: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                SolarIconsOutline.sortVertical,
                size: 18,
                color: tokens.textBody,
              ),
              const SizedBox(width: 6),
              Text(sortLabel(sort), style: context.text.secondaryMedium),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChips extends ConsumerWidget {
  const _FilterChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(roomFilterProvider);
    final counts = ref.watch(
      overviewProvider.select(
        (v) => v.value == null
            ? ''
            : [for (final f in RoomFilter.values) v.value!.counts[f]].join(','),
      ),
    );
    final numbers = counts.isEmpty ? const <String>[] : counts.split(',');
    return SizedBox(
      height: AppSpace.touch,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: RoomFilter.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final f = RoomFilter.values[i];
          final count = numbers.length > i ? numbers[i] : null;
          return _FilterChip(
            label: count == null || f == RoomFilter.all
                ? filterLabel(f)
                : '${filterLabel(f)} $count',
            semantic: count == null
                ? filterLabel(f)
                : '${filterLabel(f)}, $count rooms',
            selected: f == filter,
            onTap: () => ref.read(roomFilterProvider.notifier).set(f),
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.semantic,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String semantic;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: semantic,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: selected ? tokens.brandFill : tokens.card,
              shape: StadiumBorder(
                side: BorderSide(
                  color: selected
                      ? tokens.brand.withValues(alpha: 0.5)
                      : tokens.border,
                ),
              ),
            ),
            child: Text(
              label,
              style: context.text.secondaryMedium.copyWith(
                color: selected ? tokens.brand : tokens.textBody,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
