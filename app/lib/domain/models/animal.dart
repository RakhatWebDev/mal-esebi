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

    /// True while there is no official tag and [tag] is a temporary number.
    @Default(false) bool tagTemp,

    /// Earlier numbers of the animal, without temporary ones.
    @Default(<String>[]) List<String> oldTags,
    required Species species,
    required Sex sex,

    /// Null means the usual breed of the farm: Kazakh Whiteheaded for cattle.
    String? breed,
    CalendarDate? birthDate,

    /// True when [birthDate] was computed from an age entered by hand.
    @Default(false) bool birthApprox,
    String? motherTag,

    /// Tag or name of the father.
    String? sireTag,

    /// Number of the father in the breeding register, when he is not in the
    /// herd.
    String? sireNo,

    /// Number in the state animal register, e.g. `KZL112345678`: Latin capital
    /// letters, no spaces.
    String? inzh,

    /// Day of the entry in the state animal register.
    CalendarDate? registeredDate,

    /// Own number of the animal in the breeding register.
    String? ibsprNo,

    /// Expected calving. Only the month matters: this is its first day.
    CalendarDate? dueDate,
    CalendarDate? purchaseDate,

    /// The day the animal left the herd. Null while it is there.
    ///
    /// Always changes together with [leftReason].
    CalendarDate? leftDate,
    LeftReason? leftReason,

    /// Tenge per head. Has a meaning only for [LeftReason.sold].
    int? salePrice,
    String? breedingStatus,

    /// The latest photo. Its row can arrive later than the animal.
    String? photoId,

    /// Small drawing made from the photo, at most 20 KB before base64.
    String? avatar,
    String? notes,
    @Default(false) bool isExample,

    /// Set by the server when another animal in the herd has the same tag.
    @Default(false) bool tagConflict,
    DateTime? deletedAt,

    /// When each field was last changed; the newer change of a field wins.
    @Default(<String, DateTime>{}) Map<String, DateTime> fieldTs,
    required DateTime updatedAt,

    /// Who made the last change.
    String? updatedBy,
  }) = _Animal;

  const Animal._();

  factory Animal.fromJson(Map<String, dynamic> json) => _$AnimalFromJson(json);

  bool get isInHerd => deletedAt == null && leftDate == null;

  /// This animal with another number. The old one is remembered unless it was
  /// temporary.
  Animal withTag(String newTag, {required bool isTemporary}) => copyWith(
    tag: newTag,
    tagTemp: isTemporary,
    oldTags: newTag == tag || tagTemp
        ? oldTags
        : [
            for (final old in {...oldTags, tag})
              if (old != newTag) old,
          ],
  );
}
