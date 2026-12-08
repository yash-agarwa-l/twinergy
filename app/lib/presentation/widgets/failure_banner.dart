import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../domain/entities/failure.dart';
import '../router/routes.dart';
import '../theme/app_tokens.dart';
import 'buttons.dart';

/// A failed action in words. When the admin key is missing or wrong it links to Settings.
class FailureBanner extends StatelessWidget {
  const FailureBanner({super.key, required this.failure, this.beforeLeave});

  final Failure failure;

  /// Called before going to Settings, for example to close a sheet.
  final VoidCallback? beforeLeave;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final needsKey = failure.kind == FailureKind.unauthorized;
    final colors = needsKey ? tokens.elevated : tokens.high;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  needsKey
                      ? SolarIconsOutline.key
                      : SolarIconsOutline.dangerCircle,
                  size: 18,
                  color: colors.fg,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    needsKey
                        ? 'An admin key is needed for this. Add the right one in Settings.'
                        : failure.message,
                    style: context.text.body.copyWith(color: colors.fg),
                  ),
                ),
              ],
            ),
            if (needsKey) ...[
              const SizedBox(height: 8),
              QuietButton(
                label: 'Open Settings',
                icon: SolarIconsOutline.settings,
                onPressed: () {
                  beforeLeave?.call();
                  context.go(Routes.settings);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
