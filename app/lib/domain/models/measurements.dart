import 'package:freezed_annotation/freezed_annotation.dart';

part 'measurements.freezed.dart';
part 'measurements.g.dart';

/// Body measurements taken with the lidar, see `docs/03-PHOTO-WEIGHT.md`.
///
/// A size that could not be measured is null, never 0.
@freezed
abstract class Measurements with _$Measurements {
  const factory Measurements({
    double? bodyLengthCm,
    double? withersHeightCm,
    double? hipHeightCm,
    double? chestDepthCm,
    double? bodyWidthCm,
    double? heartGirthCm,
    @JsonKey(name: 'side_area_m2') double? sideAreaM2,
    required double distanceM,
    required double angleDeg,

    /// Share of the animal's pixels with valid depth, 0 to 1.
    required double depthValidRatio,
    required int framesUsed,

    /// Score of the best frame, 0 to 1.
    required double quality,
  }) = _Measurements;

  factory Measurements.fromJson(Map<String, dynamic> json) =>
      _$MeasurementsFromJson(json);
}
