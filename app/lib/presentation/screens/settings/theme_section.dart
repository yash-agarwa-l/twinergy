import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/settings_provider.dart';
import '../../../domain/entities/app_settings.dart';
import '../../widgets/app_card.dart';
import '../../widgets/segmented_switch.dart';

class ThemeSection extends ConsumerWidget {
  const ThemeSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
    child: SegmentedSwitch<ThemeModeSetting>(
      options: const [
        (ThemeModeSetting.system, 'System'),
        (ThemeModeSetting.light, 'Light'),
        (ThemeModeSetting.dark, 'Dark'),
      ],
      value: ref.watch(settingsProvider.select((s) => s.themeMode)),
      onChanged: ref.read(settingsProvider.notifier).setThemeMode,
    ),
  );
}
