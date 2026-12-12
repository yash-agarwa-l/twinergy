import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/app_settings.dart';
import '../domain/repositories/settings_repository.dart';
import 'api_client.dart';

const _definedUrl = String.fromEnvironment('API_URL');

/// The Azure Container Instances server; release builds use it unless API_URL is given.
const _cloudUrl = 'http://twinergy-2953b1.indiasouthcentral.azurecontainer.io:3000';

class PrefsSettingsRepository implements SettingsRepository {
  PrefsSettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  @override
  String get defaultBaseUrl {
    if (_definedUrl.isNotEmpty) return normalizeBaseUrl(_definedUrl);
    // The website is served by the backend itself, so it talks to where it came from.
    if (kIsWeb && kReleaseMode) return normalizeBaseUrl(Uri.base.origin);
    if (kReleaseMode) return _cloudUrl;
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return android ? 'http://10.0.2.2:3000' : 'http://localhost:3000';
  }

  @override
  AppSettings load() => AppSettings(
    baseUrl: _prefs.getString('baseUrl') ?? defaultBaseUrl,
    adminKey: _prefs.getString('adminKey') ?? '',
    displayName: _prefs.getString('displayName') ?? '',
    themeMode: ThemeModeSetting.values.firstWhere(
      (m) => m.name == _prefs.getString('themeMode'),
      orElse: () => ThemeModeSetting.system,
    ),
  );

  @override
  Future<void> save(AppSettings settings) async {
    // Storing the default would pin it, so a build with another API_URL would not apply.
    if (settings.baseUrl == defaultBaseUrl) {
      await _prefs.remove('baseUrl');
    } else {
      await _prefs.setString('baseUrl', settings.baseUrl);
    }
    await _prefs.setString('adminKey', settings.adminKey);
    await _prefs.setString('displayName', settings.displayName);
    await _prefs.setString('themeMode', settings.themeMode.name);
  }
}
