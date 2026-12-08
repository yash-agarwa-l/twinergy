import '../entities/live_message.dart';

abstract class LiveFeed {
  /// Connects when listened to and disconnects when the subscription is cancelled.
  /// Reconnects by itself and reports each change as a [LiveStatus].
  Stream<LiveMessage> connect();
}
