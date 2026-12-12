import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../application/alerts_provider.dart';
import '../../application/settings_provider.dart';
import '../router/routes.dart';
import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';

/// Left navigation for wide windows. It sits outside the navigator, so it stays
/// visible on room and device pages too.
class AppSideNav extends ConsumerStatefulWidget {
  const AppSideNav({super.key, required this.router});

  static const width = 240.0;

  final GoRouter router;

  @override
  ConsumerState<AppSideNav> createState() => _AppSideNavState();
}

class _AppSideNavState extends ConsumerState<AppSideNav> {
  static const _items = [
    ('Overview', SolarIconsOutline.home2, Routes.overview),
    ('Alerts', SolarIconsOutline.bell, Routes.alerts),
    ('Devices', SolarIconsOutline.cpu, Routes.devices),
    ('Settings', SolarIconsOutline.settings, Routes.settings),
  ];

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_onRoute);
  }

  @override
  void didUpdateWidget(AppSideNav old) {
    super.didUpdateWidget(old);
    if (old.router != widget.router) {
      old.router.routerDelegate.removeListener(_onRoute);
      widget.router.routerDelegate.addListener(_onRoute);
    }
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_onRoute);
    super.dispose();
  }

  void _onRoute() {
    if (mounted) setState(() {});
  }

  /// Room pages belong to Overview, device pages to Devices.
  int _selected() {
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    if (path.startsWith(Routes.alerts)) return 1;
    if (path.startsWith(Routes.devices)) return 2;
    if (path.startsWith(Routes.settings)) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final alerts = ref.watch(activeAlertCountProvider);
    final server = ref.watch(settingsProvider.select((s) => s.baseUrl));
    final host = Uri.tryParse(server)?.host ?? server;
    final selected = _selected();
    return Material(
      color: tokens.card,
      child: Container(
        width: AppSideNav.width,
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: tokens.hairline)),
        ),
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 72,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.page,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      header: true,
                      child: Text(
                        'TWINERGY',
                        style: context.text.roomTitle.copyWith(
                          color: tokens.brand,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < _items.length; i++)
                _NavItem(
                  label: _items[i].$1,
                  icon: _items[i].$2,
                  selected: i == selected,
                  badge: i == 1 && alerts > 0 ? alerts : 0,
                  onTap: () => widget.router.go(_items[i].$3),
                ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  0,
                  AppSpace.page,
                  AppSpace.page,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Server', style: context.text.micro),
                    const SizedBox(height: 2),
                    Text(
                      host,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = selected ? tokens.brand : tokens.textBody;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Semantics(
        button: true,
        selected: selected,
        label: badge > 0 ? '$label, $badge active' : label,
        excludeSemantics: true,
        child: Material(
          color: selected ? tokens.brandFill : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(
              height: AppSpace.touch,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Icon(icon, size: 22, color: color),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        style:
                            (selected
                                    ? context.text.bodyStrong
                                    : context.text.body)
                                .copyWith(color: color),
                      ),
                    ),
                    if (badge > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.high.fill,
                          border: Border.all(color: tokens.high.border),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$badge',
                          style: context.text.microMedium.copyWith(
                            color: tokens.high.fg,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
