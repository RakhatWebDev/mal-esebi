import 'package:freezed_annotation/freezed_annotation.dart';

import 'calendar_date.dart';
import 'codes.dart';
import 'utc_date_time.dart';

part 'hay_config.freezed.dart';
part 'hay_config.g.dart';

/// Hay stock, norms and winters, one per farm.
///
/// Every phone computes what was eaten itself: it may not know the whole herd
/// yet, so its result must not become the stock of the others. For that norms,
/// frost and winters are kept with their days, and only a person changes the
/// stock.
@freezed
abstract class HayConfig with _$HayConfig {
  @JsonSerializable(converters: [UtcDateTimeConverter(), IntByDayConverter()])
  const factory HayConfig({
    required String farmId,

    /// For the next winter, and for this one while it is not in [winters].
    @Default(180) int daysOnHay,

    /// Days on hay by the first day of a winter. A winter of 0 days was
    /// removed. The stock decreases only in winter.
    @Default(<CalendarDate, int>{}) Map<CalendarDate, int> winters,

    /// Tonnes that there were on [stockDate].
    @Default(0) double stockT,

    /// Null until the stock is entered.
    CalendarDate? stockDate,

    /// Weight of one bale. Null while the stock is entered in tonnes.
    int? baleKg,

    /// Percent added to the norms by the day from which it acts.
    @Default(<CalendarDate, int>{}) Map<CalendarDate, int> frost,
    @Default(HayNorms()) HayNorms norms,

    /// Keys are the names of the columns. Norms, winters and frost have a time
    /// for each key, e.g. `norms.cow` or `frost.2026-12-26`.
    @Default(<String, DateTime>{}) Map<String, DateTime> fieldTs,
  }) = _HayConfig;

  const HayConfig._();

  factory HayConfig.fromJson(Map<String, dynamic> json) =>
      _$HayConfigFromJson(json);

  /// Percent that is added to the norms on [day].
  int frostOn(CalendarDate day) => _lastBy(day, frost) ?? 0;
}

/// Kilograms of hay per head per day.
@freezed
abstract class HayNorms with _$HayNorms {
  const factory HayNorms({
    @Default(10) double cow,
    @Default(16) double bull,
    @Default(7) double heifer,
    @Default(6) double steer,
    @Default(3) double calf,
    @Default(1.5) double sheep,

    /// Norms that replace the ones above, by the day from which they act.
    @Default(<AnimalGroup, Map<CalendarDate, double>>{})
    Map<AnimalGroup, Map<CalendarDate, double>> changes,
  }) = _HayNorms;

  const HayNorms._();

  /// A norm that acts from some day is `cow@2026-12-26`: the server merges norms
  /// key by key, so all of them are on one level.
  factory HayNorms.fromJson(Map<String, dynamic> json) {
    const usual = HayNorms();
    double first(AnimalGroup group) =>
        (json[group.code] as num? ?? usual._first(group)).toDouble();

    final changes = <AnimalGroup, Map<CalendarDate, double>>{};
    for (final group in AnimalGroup.values) {
      for (final MapEntry(:key, value: kg) in json.entries) {
        if (!key.startsWith('${group.code}@')) continue;
        final day = CalendarDate.fromJson(key.substring(group.code.length + 1));
        (changes[group] ??= {})[day] = (kg as num).toDouble();
      }
    }
    return HayNorms(
      cow: first(AnimalGroup.cow),
      bull: first(AnimalGroup.bull),
      heifer: first(AnimalGroup.heifer),
      steer: first(AnimalGroup.steer),
      calf: first(AnimalGroup.calf),
      sheep: first(AnimalGroup.sheep),
      changes: changes,
    );
  }

  Map<String, dynamic> toJson() => {
    for (final group in AnimalGroup.values) group.code: _first(group),
    for (final MapEntry(key: group, value: byDay) in changes.entries)
      for (final MapEntry(key: day, value: kg) in byDay.entries)
        '${group.code}@$day': kg,
  };

  /// The norm of [group] on [day].
  double of(AnimalGroup group, CalendarDate day) =>
      _lastBy(day, changes[group] ?? const {}) ?? _first(group);

  double _first(AnimalGroup group) => switch (group) {
    AnimalGroup.cow => cow,
    AnimalGroup.bull => bull,
    AnimalGroup.heifer => heifer,
    AnimalGroup.steer => steer,
    AnimalGroup.calf => calf,
    AnimalGroup.sheep => sheep,
  };
}

/// The value of the last of the days that is not after [day].
T? _lastBy<T>(CalendarDate day, Map<CalendarDate, T> byDay) {
  CalendarDate? last;
  for (final from in byDay.keys) {
    if (from <= day && (last == null || from > last)) last = from;
  }
  return byDay[last];
}

/// `{"2026-11-01": 180}`
class IntByDayConverter
    implements JsonConverter<Map<CalendarDate, int>, Map<String, dynamic>> {
  const IntByDayConverter();

  @override
  Map<CalendarDate, int> fromJson(Map<String, dynamic> json) => json.map(
    (day, value) =>
        MapEntry(CalendarDate.fromJson(day), (value as num).toInt()),
  );

  @override
  Map<String, dynamic> toJson(Map<CalendarDate, int> byDay) =>
      byDay.map((day, value) => MapEntry('$day', value));
}
