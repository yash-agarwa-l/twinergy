import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../domain/entities/live_message.dart';
import '../domain/repositories/live_feed.dart';
import 'dto/history_dto.dart';
import 'dto/json_utils.dart';
import 'dto/room_dto.dart';

/// The server pings every 10 s, so 15 s of silence means the connection is dead.
const _silenceLimit = Duration(seconds: 15);
const _maxBackoff = Duration(seconds: 30);

class LiveSocket implements LiveFeed {
  LiveSocket(String baseUrl)
    : _uri = Uri.parse(
        '${baseUrl.replaceFirst(RegExp('^http'), 'ws')}/api/live',
      );

  final Uri _uri;

  @override
  Stream<LiveMessage> connect() {
    late final StreamController<LiveMessage> controller;
    _Session? session;
    controller = StreamController<LiveMessage>(
      onListen: () => session = _Session(_uri, controller.add)..start(),
      onCancel: () => session?.close(),
    );
    return controller.stream;
  }
}

class _Session {
  _Session(this._uri, this._emit);

  final Uri _uri;
  final void Function(LiveMessage) _emit;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _watchdog;
  Timer? _retry;
  bool _closed = false;
  bool _connected = false;
  int _attempt = 0;

  Future<void> start() async {
    final channel = WebSocketChannel.connect(_uri);
    _channel = channel;
    try {
      await channel.ready;
    } on Object {
      if (_channel == channel) _lost();
      return;
    }
    if (_closed || _channel != channel) return;
    channel.sink.add(jsonEncode({'type': 'subscribe', 'rooms': 'all'}));
    _subscription = channel.stream.listen(
      _onData,
      onError: (Object _) => _lost(),
      onDone: _lost,
    );
    _setConnected(true);
    _armWatchdog();
  }

  void _onData(dynamic data) {
    _attempt = 0;
    _armWatchdog();
    try {
      final json = jsonDecode(data as String) as Json;
      switch (json['type']) {
        case 'room':
          _emit(
            LiveRoomUpdate(
              room: roomFromJson(json['room'] as Json),
              serverTime: parseTime(json['serverTime']),
            ),
          );
        case 'alerts':
          _emit(const LiveAlertsChanged());
        case 'event':
          _emit(LiveRoomEvent(eventFromJson(json['event'] as Json)));
      }
    } on Object {
      // A message we cannot read must not drop the connection.
    }
  }

  void _armWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer(_silenceLimit, _lost);
  }

  void _lost() {
    if (_closed) return;
    _teardown();
    _setConnected(false);
    final seconds = min(_maxBackoff.inSeconds, 1 << min(_attempt, 5));
    _attempt++;
    _retry = Timer(Duration(seconds: seconds), start);
  }

  void _setConnected(bool value) {
    if (_connected == value) return;
    _connected = value;
    _emit(LiveStatus(connected: value));
  }

  void _teardown() {
    _watchdog?.cancel();
    _retry?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    _subscription = null;
    _channel = null;
  }

  void close() {
    _closed = true;
    _teardown();
  }
}
