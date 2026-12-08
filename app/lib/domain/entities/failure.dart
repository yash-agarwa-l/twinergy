enum FailureKind {
  network,
  timeout,
  unauthorized,
  notFound,
  conflict,
  invalid,
  server,
  unknown,
}

class Failure implements Exception {
  const Failure(this.kind, this.message, {this.code});

  final FailureKind kind;

  /// Fit to show to people as is.
  final String message;
  final String? code;

  bool get isConnectivity =>
      kind == FailureKind.network || kind == FailureKind.timeout;

  @override
  String toString() => message;
}
