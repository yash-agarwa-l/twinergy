import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../widgets/empty_state.dart';
import '../../widgets/page_scaffold.dart';

class RoomDetailScreen extends StatelessWidget {
  const RoomDetailScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Room',
    showBack: true,
    children: [EmptyState(icon: SolarIconsOutline.hourglass, title: roomId)],
  );
}
