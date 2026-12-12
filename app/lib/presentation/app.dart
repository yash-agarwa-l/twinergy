import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/settings_provider.dart';
import '../domain/entities/app_settings.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';
import 'widgets/app_side_nav.dart';
import 'widgets/breakpoints.dart';

class TwinergyApp extends ConsumerWidget {
  const TwinergyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Twinergy',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: switch (mode) {
        ThemeModeSetting.system => ThemeMode.system,
        ThemeModeSetting.light => ThemeMode.light,
        ThemeModeSetting.dark => ThemeMode.dark,
      },
      routerConfig: router,
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Breakpoints.hasSidebar(context)
            ? Row(
                children: [
                  AppSideNav(router: router),
                  Expanded(child: child!),
                ],
              )
            : child!,
      ),
    );
  }
}
