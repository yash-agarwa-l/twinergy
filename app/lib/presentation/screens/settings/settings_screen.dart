import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/settings_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/page_scaffold.dart';
import '../../widgets/section_header.dart';
import 'about_section.dart';
import 'saved_text_setting.dart';
import 'server_section.dart';
import 'theme_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(settingsProvider.notifier);
    return PageScaffold(
      children: [
        SectionHeader('Server'),
        const SizedBox(height: AppSpace.header),
        const ServerSection(),
        const SizedBox(height: AppSpace.section),
        SectionHeader('Appearance'),
        const SizedBox(height: AppSpace.header),
        const ThemeSection(),
        const SizedBox(height: AppSpace.section),
        SectionHeader('You'),
        const SizedBox(height: AppSpace.header),
        Consumer(
          builder: (context, ref, _) => SavedTextSetting(
            label: 'Your name',
            help:
                'Sent with every acknowledgement and count reset, so the log shows who did it.',
            hint: 'For example Ravi, warden J block',
            value: ref.watch(settingsProvider.select((s) => s.displayName)),
            maxLength: 64,
            onSave: notifier.setDisplayName,
          ),
        ),
        const SizedBox(height: AppSpace.section),
        SectionHeader('Admin key'),
        const SizedBox(height: AppSpace.header),
        Consumer(
          builder: (context, ref, _) => SavedTextSetting(
            label: 'Admin key',
            help:
                'Optional. Needed only when the server asks for it to add rooms, assign devices, change thresholds or reset counts. Kept on this device.',
            value: ref.watch(settingsProvider.select((s) => s.adminKey)),
            secret: true,
            onSave: notifier.setAdminKey,
          ),
        ),
        const SizedBox(height: AppSpace.section),
        SectionHeader('About'),
        const SizedBox(height: AppSpace.header),
        const AboutSection(),
      ],
    );
  }
}
