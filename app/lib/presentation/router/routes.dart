abstract final class Routes {
  static const overview = '/overview';
  static const alerts = '/alerts';
  static const devices = '/devices';
  static const settings = '/settings';

  static String room(String id) => '/rooms/${Uri.encodeComponent(id)}';
  static String roomHistory(String id) => '${room(id)}/history';
  static String roomSettings(String id) => '${room(id)}/settings';
  static String device(String deviceId) =>
      '/devices/${Uri.encodeComponent(deviceId)}';
}
