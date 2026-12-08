import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../screens/alerts/alerts_screen.dart';
import '../screens/device_detail/device_detail_screen.dart';
import '../screens/devices/devices_screen.dart';
import '../screens/history/history_screen.dart';
import '../screens/overview/overview_screen.dart';
import '../screens/room_detail/room_detail_screen.dart';
import '../screens/room_settings/room_settings_screen.dart';
import '../screens/settings/settings_screen.dart';
import 'app_shell.dart';
import 'routes.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.overview,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.overview,
                builder: (_, _) => const OverviewScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.alerts,
                builder: (_, _) => const AlertsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.devices,
                builder: (_, _) => const DevicesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                builder: (_, _) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/rooms/:id',
        builder: (_, state) =>
            RoomDetailScreen(roomId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'history',
            builder: (_, state) =>
                HistoryScreen(roomId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: 'settings',
            builder: (_, state) =>
                RoomSettingsScreen(roomId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/devices/:deviceId',
        builder: (_, state) =>
            DeviceDetailScreen(deviceId: state.pathParameters['deviceId']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
