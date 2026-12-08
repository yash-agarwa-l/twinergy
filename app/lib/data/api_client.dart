import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/entities/failure.dart';

const _timeout = Duration(seconds: 10);

String normalizeBaseUrl(String input) {
  var url = input.trim();
  if (url.isEmpty) return url;
  if (!url.contains('://')) url = 'http://$url';
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  return url;
}

class ApiClient {
  ApiClient({required String baseUrl, this.adminKey = '', http.Client? client})
    : baseUrl = normalizeBaseUrl(baseUrl),
      _http = client ?? http.Client();

  final String baseUrl;
  final String adminKey;
  final http.Client _http;

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String?> query = const {},
  }) async => _json(await _send('GET', path, query: query));

  Future<String> getText(
    String path, {
    Map<String, String?> query = const {},
  }) async => utf8.decode((await _send('GET', path, query: query)).bodyBytes);

  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, Object?> body,
  ) async => _json(await _send('POST', path, body: body));

  Future<Map<String, dynamic>> putJson(
    String path,
    Map<String, Object?> body,
  ) async => _json(await _send('PUT', path, body: body));

  /// Turns a reply that does not look as documented into a Failure.
  static T decode<T>(T Function() map) {
    try {
      return map();
    } on Failure {
      rethrow;
    } on Object {
      throw const Failure(
        FailureKind.unknown,
        'The server sent a reply this app does not understand. Update the app or the server.',
      );
    }
  }

  void close() => _http.close();

  Map<String, dynamic> _json(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } on Object {
      throw const Failure(
        FailureKind.unknown,
        'This address answers, but not as a Twinergy server. Check it in Settings.',
      );
    }
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String?> query = const {},
    Map<String, Object?>? body,
  }) async {
    final params = {
      for (final e in query.entries)
        if (e.value != null) e.key: e.value!,
    };
    final base = Uri.tryParse('$baseUrl$path');
    if (base == null || base.host.isEmpty) {
      throw const Failure(
        FailureKind.invalid,
        'The server address is not valid. Check it in Settings.',
      );
    }
    final uri = base.replace(queryParameters: params.isEmpty ? null : params);
    final request = http.Request(method, uri)
      ..headers['accept'] = 'application/json';
    if (adminKey.isNotEmpty) request.headers['x-admin-key'] = adminKey;
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(_timeout),
      ).timeout(_timeout);
    } on TimeoutException {
      throw const Failure(
        FailureKind.timeout,
        'The server took too long to answer. Check your connection and try again.',
      );
    } on Object {
      throw const Failure(
        FailureKind.network,
        'Cannot reach the server. Check your connection and the server address in Settings.',
      );
    }
    final ok = response.statusCode >= 200 && response.statusCode < 300;
    if (ok) return response;
    throw _failureFor(response);
  }

  Failure _failureFor(http.Response response) {
    String? code;
    String? message;
    try {
      final error =
          (jsonDecode(utf8.decode(response.bodyBytes)) as Map)['error'] as Map;
      code = error['code'] as String?;
      message = error['message'] as String?;
    } on Object {
      // Not the documented error shape; fall back to the status code.
    }
    final status = response.statusCode;
    if (status == 401) {
      return Failure(
        FailureKind.unauthorized,
        'The admin key is missing or wrong. Add the right one in Settings.',
        code: code,
      );
    }
    if (status >= 500) {
      return Failure(
        FailureKind.server,
        'The server had a problem. Try again in a moment.',
        code: code,
      );
    }
    final kind = switch (status) {
      404 => FailureKind.notFound,
      409 => FailureKind.conflict,
      400 || 403 => FailureKind.invalid,
      _ => FailureKind.unknown,
    };
    return Failure(
      kind,
      message ?? 'The server could not do that (error $status).',
      code: code,
    );
  }
}
