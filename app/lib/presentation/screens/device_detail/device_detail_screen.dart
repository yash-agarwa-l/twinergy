import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../widgets/empty_state.dart';
import '../../widgets/page_scaffold.dart';

class DeviceDetailScreen extends StatelessWidget {
  const DeviceDetailScreen({super.key, required this.deviceId});

  final String deviceId;

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Device',
    showBack: true,
    children: [EmptyState(icon: SolarIconsOutline.hourglass, title: deviceId)],
  );
}
