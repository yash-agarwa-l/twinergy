import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/alerts_provider.dart';
import '../widgets/app_bottom_bar.dart';
import '../widgets/breakpoints.dart';
import '../widgets/shell_scope.dart';

/// Four tabs that keep their own scroll position and navigation state.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (Breakpoints.hasSidebar(context)) return shell;
    final alerts = ref.watch(activeAlertCountProvider);
    return ShellScope(
      child: Stack(
        children: [
          Positioned.fill(child: shell),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AppBottomBar(
              currentIndex: shell.currentIndex,
              alertCount: alerts,
              onSelected: (index) => shell.goBranch(
                index,
                initialLocation: index == shell.currentIndex,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
