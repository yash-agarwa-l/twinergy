import 'package:flutter/material.dart';

import 'app_tokens.dart';

ThemeData buildTheme(Brightness brightness) {
  final tokens = brightness == Brightness.light
      ? AppTokens.light
      : AppTokens.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppTokens.light.brand,
        brightness: brightness,
      ).copyWith(
        primary: tokens.brand,
        onPrimary: brightness == Brightness.light
            ? Colors.white
            : const Color(0xFF3A0F1A),
        surface: tokens.card,
        onSurface: tokens.textStrong,
        outline: tokens.border,
        outlineVariant: tokens.hairline,
        error: tokens.high.fg,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: tokens.background,
    canvasColor: tokens.background,
    fontFamily: 'Inter',
    textTheme: tokens.text.textTheme,
    extensions: [tokens],
    dividerColor: tokens.hairline,
    splashFactory: InkRipple.splashFactory,
    dialogTheme: DialogThemeData(
      backgroundColor: tokens.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: tokens.border),
      ),
      titleTextStyle: tokens.text.sectionTitle,
      contentTextStyle: tokens.text.body,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: tokens.textStrong,
      contentTextStyle: tokens.text.body.copyWith(color: tokens.background),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: tokens.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: tokens.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: tokens.brand, width: 1.5),
      ),
      hintStyle: tokens.text.bodyMuted,
      labelStyle: tokens.text.bodyMuted,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: tokens.brand),
  );
}
