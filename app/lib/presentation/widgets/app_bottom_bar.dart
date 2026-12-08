import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';

class AppBottomBar extends StatelessWidget {
  const AppBottomBar({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    required this.alertCount,
  });

  static const height = 64.0;

  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// A red dot shows on Alerts when this is above 0.
  final int alertCount;

  static const _items = [
    ('Overview', SolarIconsOutline.home2),
    ('Alerts', SolarIconsOutline.bell),
    ('Devices', SolarIconsOutline.cpu),
    ('Settings', SolarIconsOutline.settings),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: tokens.background.withValues(alpha: 0.85),
            border: Border(top: BorderSide(color: tokens.hairline)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpace.maxWidth,
                  ),
                  child: SizedBox(
                    height: height,
                    child: Row(
                      children: [
                        for (var i = 0; i < _items.length; i++)
                          Expanded(
                            child: _BarItem(
                              label: _items[i].$1,
                              icon: _items[i].$2,
                              selected: i == currentIndex,
                              showDot: i == 1 && alertCount > 0,
                              semanticsLabel: i == 1 && alertCount > 0
                                  ? 'Alerts, $alertCount active'
                                  : _items[i].$1,
                              onTap: () => onSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.showDot,
    required this.semanticsLabel,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool showDot;
  final String semanticsLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = selected ? tokens.brand : tokens.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 22, color: color),
                  if (showDot)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: tokens.high.fg,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: tokens.background,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                style: context.text.secondaryMedium.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
