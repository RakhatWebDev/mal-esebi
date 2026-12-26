import 'package:freezed_annotation/freezed_annotation.dart';

import 'calendar_date.dart';
import 'codes.dart';
import 'utc_date_time.dart';

part 'hay_config.freezed.dart';
part 'hay_config.g.dart';

/// Hay stock and norms, one per farm.
@freezed
abstract class HayConfig with _$HayConfig {
  @JsonSerializable(converters: [UtcDateTimeConverter()])
  const factory HayConfig({
    required String farmId,
    @Default(180) int daysOnHay,

    /// First day on hay. While it is null the stock does not decrease.
    CalendarDate? feedingFrom,

    /// Tonnes that there were on [stockDate].
    @Default(0) double stockT,

    /// Null until the stock is entered.
    CalendarDate? stockDate,

    /// Weight of one bale. Null while the stock is entered in tonnes.
    int? baleKg,

    /// Added to the norms in frost.
    @Default(0) int frostPercent,
    @Default(HayNorms()) HayNorms norms,

    /// Keys are the names of the columns; a norm is `norms.<group>`.
    @Default(<String, DateTime>{}) Map<String, DateTime> fieldTs,
  }) = _HayConfig;

  factory HayConfig.fromJson(Map<String, dynamic> json) =>
      _$HayConfigFromJson(json);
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
  }) = _HayNorms;

  const HayNorms._();

  factory HayNorms.fromJson(Map<String, dynamic> json) =>
      _$HayNormsFromJson(json);

  double of(AnimalGroup group) => switch (group) {
    AnimalGroup.cow => cow,
    AnimalGroup.bull => bull,
    AnimalGroup.heifer => heifer,
    AnimalGroup.steer => steer,
    AnimalGroup.calf => calf,
    AnimalGroup.sheep => sheep,
  };
}
