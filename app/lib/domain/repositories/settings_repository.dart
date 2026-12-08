import '../entities/app_settings.dart';

abstract class SettingsRepository {
  String get defaultBaseUrl;

  AppSettings load();

  Future<void> save(AppSettings settings);
}

abstract class ServerProbe {
  /// Returns the server's clock; throws a Failure when the address does not answer.
  Future<DateTime> check(String baseUrl);
}
