import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../widgets/empty_state.dart';
import '../../widgets/page_scaffold.dart';

class RoomSettingsScreen extends StatelessWidget {
  const RoomSettingsScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Room settings',
    showBack: true,
    children: [EmptyState(icon: SolarIconsOutline.hourglass, title: roomId)],
  );
}
