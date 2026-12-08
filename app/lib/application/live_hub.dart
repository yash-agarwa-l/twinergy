import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/live_message.dart';
import '../domain/repositories/live_feed.dart';
import 'app_active_provider.dart';
import 'repositories.dart';

/// The one socket of the app, shared by everything that reacts to live messages.
class LiveHub {
  LiveHub(this._feed);

  final LiveFeed _feed;
  final _controller = StreamController<LiveMessage>.broadcast();
  StreamSubscription<LiveMessage>? _subscription;

  bool connected = false;

  Stream<LiveMessage> get messages => _controller.stream;

  void start() {
    if (_subscription != null) return;
    _subscription = _feed.connect().listen((message) {
      if (message is LiveStatus) connected = message.connected;
      _controller.add(message);
    });
  }

  void stop() {
    _subscription?.cancel();
    _subscription = null;
    if (connected) {
      connected = false;
      _controller.add(const LiveStatus(connected: false));
    }
  }

  void dispose() {
    stop();
    _controller.close();
  }
}

final liveHubProvider = Provider<LiveHub>((ref) {
  final hub = LiveHub(ref.watch(liveFeedProvider));
  if (ref.read(appActiveProvider)) hub.start();
  ref.listen(
    appActiveProvider,
    (_, active) => active ? hub.start() : hub.stop(),
  );
  ref.onDispose(hub.dispose);
  return hub;
});
