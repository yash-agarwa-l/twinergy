import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/app_settings.dart';
import 'repositories.dart';

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

/// Changing the base URL or the admin key rebuilds every repository and the live socket.
class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(settingsRepositoryProvider).load();

  String get defaultBaseUrl =>
      ref.read(settingsRepositoryProvider).defaultBaseUrl;

  Future<void> setBaseUrl(String value) =>
      _save(state.copyWith(baseUrl: value.trim()));

  Future<void> resetBaseUrl() => setBaseUrl(defaultBaseUrl);

  Future<void> setAdminKey(String value) =>
      _save(state.copyWith(adminKey: value.trim()));

  Future<void> setDisplayName(String value) =>
      _save(state.copyWith(displayName: value.trim()));

  Future<void> setThemeMode(ThemeModeSetting value) =>
      _save(state.copyWith(themeMode: value));

  /// Asks the server at [baseUrl] for its clock without saving anything.
  /// Throws a Failure that is fit to show when it cannot be reached.
  Future<DateTime> testConnection(String baseUrl) =>
      ref.read(serverProbeProvider).check(baseUrl);

  Future<void> _save(AppSettings next) async {
    if (next == state) return;
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }
}
