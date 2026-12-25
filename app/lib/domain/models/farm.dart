import 'package:freezed_annotation/freezed_annotation.dart';

import 'codes.dart';
import 'utc_date_time.dart';

part 'farm.freezed.dart';
part 'farm.g.dart';

@freezed
abstract class Farm with _$Farm {
  @JsonSerializable(converters: [UtcDateTimeConverter()])
  const factory Farm({
    required String id,
    required String name,
    @Default(Farm.defaultRegion) String region,

    /// Six characters a worker types to join. Null until the server has
    /// registered the farm: before that it exists only on this phone.
    String? joinCode,
    @Default(FarmSettings()) FarmSettings settings,

    /// Keys are `name`, `region` and `settings.<setting>`.
    @Default(<String, DateTime>{}) Map<String, DateTime> fieldTs,
    required DateTime createdAt,
  }) = _Farm;

  factory Farm.fromJson(Map<String, dynamic> json) => _$FarmFromJson(json);

  static const defaultRegion = 'ЗКО, Казталовский р-н';
}

/// Ages at which an animal moves to the next group, in full months.
@freezed
abstract class FarmSettings with _$FarmSettings {
  const factory FarmSettings({
    /// Younger than this is a calf.
    @Default(12) int calfUntilMonths,

    /// A male younger than this is a steer, then a bull.
    @Default(24) int steerUntilMonths,

    /// A female younger than this is a heifer, then a cow.
    @Default(30) int heiferUntilMonths,
  }) = _FarmSettings;

  factory FarmSettings.fromJson(Map<String, dynamic> json) =>
      _$FarmSettingsFromJson(json);
}

@freezed
abstract class FarmMember with _$FarmMember {
  @JsonSerializable(converters: [UtcDateTimeConverter()])
  const factory FarmMember({
    required String farmId,
    required String userId,
    required MemberRole role,
    String? displayName,
    required DateTime createdAt,
  }) = _FarmMember;

  factory FarmMember.fromJson(Map<String, dynamic> json) =>
      _$FarmMemberFromJson(json);
}
