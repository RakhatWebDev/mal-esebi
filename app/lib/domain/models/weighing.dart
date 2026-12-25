import 'package:freezed_annotation/freezed_annotation.dart';

import 'calendar_date.dart';
import 'codes.dart';
import 'measurements.dart';
import 'utc_date_time.dart';

part 'weighing.freezed.dart';
part 'weighing.g.dart';

/// One weighing. Never edited: a wrong one is deleted and entered again.
@freezed
abstract class Weighing with _$Weighing {
  @JsonSerializable(converters: [UtcDateTimeConverter()])
  const factory Weighing({
    required String id,
    required String farmId,
    required String animalId,
    required CalendarDate date,

    /// More than 0 and less than [maxKg], one decimal.
    required double kg,

    /// The 80 % range. Always set for [WeighingSource.photo].
    double? kgLow,
    double? kgHigh,
    required WeighingSource source,
    String? photoId,
    Measurements? measurements,
    String? modelVersion,
    DateTime? deletedAt,
    required DateTime createdAt,
    String? createdBy,
  }) = _Weighing;

  factory Weighing.fromJson(Map<String, dynamic> json) =>
      _$WeighingFromJson(json);

  static const maxKg = 1500;
}
