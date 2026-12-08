enum ThemeModeSetting { system, light, dark }

class AppSettings {
  const AppSettings({
    required this.baseUrl,
    required this.adminKey,
    required this.displayName,
    required this.themeMode,
  });

  final String baseUrl;
  final String adminKey;
  final String displayName;
  final ThemeModeSetting themeMode;

  /// Name written to the audit trail for acknowledgements and count resets.
  String get actor =>
      displayName.trim().isEmpty ? 'App user' : displayName.trim();

  AppSettings copyWith({
    String? baseUrl,
    String? adminKey,
    String? displayName,
    ThemeModeSetting? themeMode,
  }) => AppSettings(
    baseUrl: baseUrl ?? this.baseUrl,
    adminKey: adminKey ?? this.adminKey,
    displayName: displayName ?? this.displayName,
    themeMode: themeMode ?? this.themeMode,
  );
}
