typedef Json = Map<String, dynamic>;

DateTime parseTime(Object? raw) => DateTime.parse(raw as String).toUtc();

DateTime? parseTimeOrNull(Object? raw) => raw == null ? null : parseTime(raw);

int asInt(Object? raw) => (raw as num).round();

int? asIntOrNull(Object? raw) => raw == null ? null : asInt(raw);

double asDouble(Object? raw) => (raw as num).toDouble();

double? asDoubleOrNull(Object? raw) => raw == null ? null : asDouble(raw);

List<Json> asObjects(Object? raw) => [
  for (final item in (raw as List? ?? const [])) item as Json,
];

String isoParam(DateTime t) => t.toUtc().toIso8601String();
