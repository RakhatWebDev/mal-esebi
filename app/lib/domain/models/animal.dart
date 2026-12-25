import 'package:freezed_annotation/freezed_annotation.dart';

import 'calendar_date.dart';
import 'codes.dart';
import 'utc_date_time.dart';

part 'animal.freezed.dart';
part 'animal.g.dart';

@freezed
abstract class Animal with _$Animal {
  @JsonSerializable(converters: [UtcDateTimeConverter()])
  const factory Animal({
    required String id,
    required String farmId,

    /// Ear tag number as written on the tag, e.g. `0412`.
    required String tag,
    required Species species,
    required Sex sex,

    /// Null means the usual breed of the farm: Kazakh Whiteheaded for cattle.
    String? breed,
    CalendarDate? birthDate,

    /// True when [birthDate] was computed from an age entered by hand.
    @Default(false) bool birthApprox,
    String? motherTag,

    /// Number in the state animal register, needed for subsidies in 2.0.
    String? inzh,
    CalendarDate? purchaseDate,
    CalendarDate? saleDate,
    String? breedingStatus,

    /// The latest photo. Its row can arrive later than the animal.
    String? photoId,

    /// Small drawing made from the photo, at most 20 KB before base64.
    String? avatar,
    String? notes,
    @Default(false) bool isExample,

    /// Set by the server when another animal of the farm has the same tag.
    @Default(false) bool tagConflict,
    DateTime? deletedAt,

    /// When each field was last changed; the newer change of a field wins.
    @Default(<String, DateTime>{}) Map<String, DateTime> fieldTs,
    required DateTime updatedAt,
    String? updatedBy,
  }) = _Animal;

  factory Animal.fromJson(Map<String, dynamic> json) => _$AnimalFromJson(json);
}
