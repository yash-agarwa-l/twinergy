import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/room_provider.dart';
import '../../widgets/async_view.dart';
import '../../widgets/page_scaffold.dart';
import 'room_settings_form.dart';

class RoomSettingsScreen extends ConsumerWidget {
  const RoomSettingsScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageScaffold(
    title: 'Room settings',
    showBack: true,
    children: [
      AsyncView(
        value: ref.watch(roomProvider(roomId)),
        onRetry: () => ref.invalidate(roomProvider(roomId)),
        data: (room) => RoomSettingsForm(key: ValueKey(room.id), room: room),
      ),
    ],
  );
}
