import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/overview_provider.dart';
import '../../../domain/entities/overview.dart';

import '../../../domain/services/room_rules.dart';
import '../../format/formatters.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/buttons.dart';
import '../../widgets/empty_state.dart';

sealed class _Row {
  const _Row();
}

class _HostelRow extends _Row {
  const _HostelRow(this.name);
  final String name;
}

class _FloorRow extends _Row {
  const _FloorRow(this.floor);
  final int floor;
}

class _RoomsRow extends _Row {
  const _RoomsRow(this.ids);
  final List<String> ids;
}

/// Two tiles a row on phones, up to four on wide windows.
int roomColumns(double width) => (width / 260).floor().clamp(2, 4);

List<_Row> _flatten(
  List<HostelGroup> groups, {
  required bool showHostel,
  required int columns,
}) {
  final rows = <_Row>[];
  for (final group in groups) {
    if (showHostel) rows.add(_HostelRow(group.hostel));
    for (final floor in group.floors) {
      rows.add(_FloorRow(floor.floor));
      final rooms = floor.rooms;
      for (var i = 0; i < rooms.length; i += columns) {
        rows.add(
          _RoomsRow([
            for (var j = i; j < i + columns && j < rooms.length; j++)
              rooms[j].id,
          ]),
        );
      }
    }
  }
  return rows;
}

String _layoutKey(List<HostelGroup> groups) => [
  for (final g in groups)
    '${g.hostel}|${[for (final f in g.floors) '${f.floor}:${f.rooms.map((r) => r.id).join(',')}'].join(';')}',
].join('#');

/// Rebuilds only when rooms are added, removed or reordered; each tile follows its own room.
class RoomsSliver extends ConsumerWidget {
  const RoomsSliver({super.key, required this.buildTile});

  final Widget Function(String roomId) buildTile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(
      overviewProvider.select(
        (v) => v.value == null ? '' : _layoutKey(v.value!.groups),
      ),
    );
    final data = ref.read(overviewProvider).value;
    if (data == null) return const SliverToBoxAdapter();
    if (data.isEmpty) {
      return SliverToBoxAdapter(
        child: EmptyState(
          icon: SolarIconsOutline.filter,
          title: 'No rooms match',
          message: 'Try another filter to see more rooms.',
          action: QuietButton(
            label: 'Show all rooms',
            onPressed: () =>
                ref.read(roomFilterProvider.notifier).set(RoomFilter.all),
          ),
        ),
      );
    }
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = roomColumns(constraints.crossAxisExtent);
        final rows = _flatten(
          data.groups,
          showHostel: true,
          columns: columns,
        );
        return _list(rows, columns);
      },
    );
  }

  Widget _list(List<_Row> rows, int columns) {
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final row = rows[i];
        return switch (row) {
          _HostelRow(:final name) => Padding(
            padding: EdgeInsets.only(top: i == 0 ? 8 : 24, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(name, style: context.text.sectionTitle),
            ),
          ),
          _FloorRow(:final floor) => Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Semantics(
              header: true,
              child: Text(floorName(floor), style: context.text.secondary),
            ),
          ),
          _RoomsRow(:final ids) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: 12),
                    Expanded(
                      child: c < ids.length
                          ? buildTile(ids[c])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        };
      },
    );
  }
}

class NoRoomsState extends StatelessWidget {
  const NoRoomsState({super.key, required this.onOpenDevices});

  final VoidCallback onOpenDevices;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: SolarIconsOutline.home2,
    title: 'No rooms yet',
    message:
        'Rooms are created in the Devices tab, where you also assign sensors to them.',
    action: PrimaryButton(label: 'Open Devices', onPressed: onOpenDevices),
  );
}
