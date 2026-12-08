import 'package:flutter/material.dart';

const _family = 'Inter';

/// Inter is a variable font, so the weight must be set as an axis value as well;
/// `fontWeight` alone does not pick 300 or 500 from it.
TextStyle _inter(
  double size,
  double weight,
  Color color, {
  double? height,
  double letterSpacingEm = 0,
}) => TextStyle(
  fontFamily: _family,
  fontSize: size,
  fontWeight: FontWeight.values[(weight / 100).round() - 1],
  fontVariations: [
    FontVariation('wght', weight),
    FontVariation('opsz', size.clamp(14, 32).toDouble()),
  ],
  color: color,
  height: height,
  letterSpacing: size * letterSpacingEm,
);

class AppTypography {
  AppTypography({
    required Color strong,
    required Color body,
    required Color muted,
  }) : hero = _inter(60, 500, strong, height: 1, letterSpacingEm: -0.025),
       count = _inter(24, 500, strong, height: 1.1, letterSpacingEm: -0.025),
       roomTitle = _inter(
         20,
         500,
         strong,
         height: 1.2,
         letterSpacingEm: -0.025,
       ),
       sectionTitle = _inter(
         18,
         500,
         strong,
         height: 1.3,
         letterSpacingEm: -0.025,
       ),
       metricValue = _inter(
         18,
         500,
         strong,
         height: 1.2,
         letterSpacingEm: -0.025,
       ),
       body = _inter(14, 400, body, height: 1.45),
       bodyStrong = _inter(14, 500, strong, height: 1.45),
       bodyMuted = _inter(14, 400, muted, height: 1.45),
       secondary = _inter(12, 400, muted, height: 1.4),
       secondaryMedium = _inter(12, 500, muted, height: 1.4),
       microMedium = _inter(11, 500, muted, height: 1.3),
       label = _inter(12, 500, muted, height: 1.3, letterSpacingEm: 0.1),
       micro = _inter(11, 400, muted, height: 1.3);

  /// 60 px people count on the hero card.
  final TextStyle hero;

  /// 24 px count on room tiles.
  final TextStyle count;
  final TextStyle roomTitle;
  final TextStyle sectionTitle;
  final TextStyle metricValue;
  final TextStyle body;
  final TextStyle bodyStrong;
  final TextStyle bodyMuted;
  final TextStyle secondary;

  final TextStyle secondaryMedium;
  final TextStyle microMedium;

  /// Small uppercase section label; write the text in upper case.
  final TextStyle label;

  /// 11 px, the smallest size used.
  final TextStyle micro;

  TextTheme get textTheme => TextTheme(
    displayLarge: hero,
    headlineSmall: roomTitle,
    titleLarge: roomTitle,
    titleMedium: sectionTitle,
    titleSmall: bodyStrong,
    bodyLarge: body,
    bodyMedium: body,
    bodySmall: secondary,
    labelLarge: bodyStrong,
    labelMedium: label,
    labelSmall: micro,
  );
}
