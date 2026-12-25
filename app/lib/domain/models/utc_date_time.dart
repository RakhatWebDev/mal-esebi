import 'package:json_annotation/json_annotation.dart';

/// Writes instants in UTC.
///
/// `DateTime.now().toIso8601String()` has no offset, so the server would read
/// local time as UTC and pick the wrong winner between two edits.
class UtcDateTimeConverter implements JsonConverter<DateTime, String> {
  const UtcDateTimeConverter();

  @override
  DateTime fromJson(String json) => DateTime.parse(json).toUtc();

  @override
  String toJson(DateTime object) => object.toUtc().toIso8601String();
}
