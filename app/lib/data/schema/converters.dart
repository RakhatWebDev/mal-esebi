import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/models.dart';

class CalendarDateConverter extends TypeConverter<CalendarDate, String> {
  const CalendarDateConverter();

  @override
  CalendarDate fromSql(String fromDb) => CalendarDate.fromJson(fromDb);

  @override
  String toSql(CalendarDate value) => value.toJson();
}

/// Stores [Coded.code], the same value as in Postgres and in sync JSON.
class CodeConverter<T extends Coded> extends TypeConverter<T, String> {
  const CodeConverter(this.values);

  final List<T> values;

  @override
  T fromSql(String fromDb) => values.firstWhere((v) => v.code == fromDb);

  @override
  String toSql(T value) => value.code;
}

class FieldTsConverter extends TypeConverter<Map<String, DateTime>, String> {
  const FieldTsConverter();

  @override
  Map<String, DateTime> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as Map<String, dynamic>).map(
        (field, ts) => MapEntry(field, DateTime.parse(ts as String).toUtc()),
      );

  @override
  String toSql(Map<String, DateTime> value) => jsonEncode(
    value.map((field, ts) => MapEntry(field, ts.toUtc().toIso8601String())),
  );
}

/// Stores numbers by day as a JSON object.
class ByDayConverter extends TypeConverter<Map<CalendarDate, int>, String> {
  const ByDayConverter();

  static const _json = IntByDayConverter();

  @override
  Map<CalendarDate, int> fromSql(String fromDb) =>
      _json.fromJson(jsonDecode(fromDb) as Map<String, dynamic>);

  @override
  String toSql(Map<CalendarDate, int> value) => jsonEncode(_json.toJson(value));
}

/// Stores texts as a JSON array.
class TextListConverter extends TypeConverter<List<String>, String> {
  const TextListConverter();

  @override
  List<String> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as List<dynamic>).cast();

  @override
  String toSql(List<String> value) => jsonEncode(value);
}

/// Stores an object as JSON text.
class JsonTextConverter<T> extends TypeConverter<T, String> {
  const JsonTextConverter(this.decode);

  final T Function(Map<String, dynamic> json) decode;

  @override
  T fromSql(String fromDb) =>
      decode(jsonDecode(fromDb) as Map<String, dynamic>);

  @override
  String toSql(T value) => jsonEncode(value);
}

class JsonMapConverter extends TypeConverter<Map<String, dynamic>, String> {
  const JsonMapConverter();

  @override
  Map<String, dynamic> fromSql(String fromDb) =>
      jsonDecode(fromDb) as Map<String, dynamic>;

  @override
  String toSql(Map<String, dynamic> value) => jsonEncode(value);
}
