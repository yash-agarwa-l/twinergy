import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../router/routes.dart';
import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';
import 'app_icon_button.dart';

/// Translucent blurred header with a hairline below. Without a [title] it shows the
/// TWINERGY wordmark.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    this.title,
    this.showBack = false,
    this.actions = const [],
    this.maxWidth = AppSpace.maxWidth,
  });

  static const height = 56.0;

  final String? title;
  final bool showBack;

  /// Usually AppIconButtons.
  final List<Widget> actions;

  /// Matches the page column below it.
  final double maxWidth;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: tokens.background.withValues(alpha: 0.8),
            border: Border(bottom: BorderSide(color: tokens.hairline)),
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: SizedBox(
                  height: height,
                  child: Row(
                    children: [
                      if (showBack)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: AppIconButton(
                            icon: SolarIconsOutline.arrowLeft,
                            label: 'Back',
                            onPressed: () => context.canPop()
                                ? Navigator.of(context).maybePop()
                                : context.go(Routes.overview),
                          ),
                        )
                      else
                        const SizedBox(width: AppSpace.page),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title ?? 'TWINERGY',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: title == null
                                ? context.text.roomTitle.copyWith(
                                    color: tokens.brand,
                                    letterSpacing: 1,
                                  )
                                : context.text.sectionTitle,
                          ),
                        ),
                      ),
                      ...actions,
                      const SizedBox(width: 8),
                    ],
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
