import 'package:flutter/material.dart';

import '../../domain/entities/enums.dart';
import 'app_typography.dart';

class BandColors {
  const BandColors({
    required this.fg,
    required this.fill,
    required this.border,
  });

  final Color fg;
  final Color fill;
  final Color border;
}

class AppTokens extends ThemeExtension<AppTokens> {
  AppTokens({
    required this.background,
    required this.card,
    required this.border,
    required this.hairline,
    required this.textStrong,
    required this.textBody,
    required this.textMuted,
    required this.brand,
    required this.brandFill,
    required this.brandBorder,
    required this.gold,
    required this.goldText,
    required this.neutralFill,
    required this.good,
    required this.elevated,
    required this.high,
    required this.shadow,
  }) : text = AppTypography(
         strong: textStrong,
         body: textBody,
         muted: textMuted,
       );

  final Color background;
  final Color card;
  final Color border;

  /// Divider lines inside cards.
  final Color hairline;
  final Color textStrong;
  final Color textBody;
  final Color textMuted;
  final Color brand;

  /// Fill and border of brand-tinted chips.
  final Color brandFill;
  final Color brandBorder;

  /// Attention accent for borders and lines; use [goldText] for text.
  final Color gold;
  final Color goldText;

  /// Fill of the stone "Vacant" chip and of neutral tags.
  final Color neutralFill;
  final BandColors good;
  final BandColors elevated;
  final BandColors high;
  final Color shadow;
  final AppTypography text;

  BandColors band(Co2Band band) => switch (band) {
    Co2Band.good => good,
    Co2Band.elevated => elevated,
    Co2Band.high => high,
  };

  static final light = AppTokens(
    background: const Color(0xFFFCFBF9),
    card: const Color(0xFFFFFFFF),
    border: const Color(0xFFE7E5E4).withValues(alpha: 0.8),
    hairline: const Color(0xFFF5F5F4),
    textStrong: const Color(0xFF1C1917),
    textBody: const Color(0xFF44403C),
    textMuted: const Color(0xFF78716C),
    brand: const Color(0xFF711E32),
    brandFill: const Color(0xFF711E32).withValues(alpha: 0.05),
    brandBorder: const Color(0xFF711E32).withValues(alpha: 0.10),
    gold: const Color(0xFFB59A59),
    goldText: const Color(0xFF7F6830),
    neutralFill: const Color(0xFFF5F5F4),
    good: BandColors(
      fg: const Color(0xFF047857),
      fill: const Color(0xFFECFDF5),
      border: const Color(0xFF047857).withValues(alpha: 0.15),
    ),
    elevated: const BandColors(
      fg: Color(0xFFB45309),
      fill: Color(0xFFFFFBEB),
      border: Color(0xFFFEF3C7),
    ),
    high: const BandColors(
      fg: Color(0xFFBE123C),
      fill: Color(0xFFFFF1F2),
      border: Color(0xFFFFE4E6),
    ),
    shadow: const Color(0x0D000000),
  );

  static final dark = AppTokens(
    background: const Color(0xFF0A0A0C),
    card: const Color(0xFF111113),
    border: const Color(0x0DFFFFFF),
    hairline: const Color(0x0DFFFFFF),
    textStrong: const Color(0xFFFFFFFF),
    textBody: const Color(0xFFD6D3D1),
    textMuted: const Color(0xFFA8A29E),
    brand: const Color(0xFFE2B7C1),
    brandFill: const Color(0x0DFFFFFF),
    brandBorder: const Color(0x1AFFFFFF),
    gold: const Color(0xFFB59A59),
    goldText: const Color(0xFFB59A59),
    neutralFill: const Color(0x0DFFFFFF),
    good: BandColors(
      fg: const Color(0xFF34D399),
      fill: const Color(0xFF022C22).withValues(alpha: 0.4),
      border: const Color(0xFF34D399).withValues(alpha: 0.15),
    ),
    elevated: BandColors(
      fg: const Color(0xFFFBBF24),
      fill: const Color(0xFF451A03).withValues(alpha: 0.3),
      border: const Color(0xFF78350F).withValues(alpha: 0.3),
    ),
    high: BandColors(
      fg: const Color(0xFFFB7185),
      fill: const Color(0xFF4C0519).withValues(alpha: 0.4),
      border: const Color(0xFF881337).withValues(alpha: 0.3),
    ),
    shadow: const Color(0x00000000),
  );

  @override
  AppTokens copyWith() => this;

  @override
  AppTokens lerp(AppTokens? other, double t) => t < 0.5 ? this : other ?? this;
}

extension AppThemeContext on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
  AppTypography get text => tokens.text;
}
