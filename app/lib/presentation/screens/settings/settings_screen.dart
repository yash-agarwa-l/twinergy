import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../widgets/empty_state.dart';
import '../../widgets/page_scaffold.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => const PageScaffold(
    children: [
      EmptyState(icon: SolarIconsOutline.hourglass, title: 'Settings'),
    ],
  );
}
