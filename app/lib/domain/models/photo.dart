import 'package:freezed_annotation/freezed_annotation.dart';

import 'codes.dart';
import 'utc_date_time.dart';

part 'photo.freezed.dart';
part 'photo.g.dart';

@freezed
abstract class Photo with _$Photo {
  @JsonSerializable(converters: [UtcDateTimeConverter()])
  const factory Photo({
    required String id,
    required String farmId,
    required String animalId,

    /// Path in the `photos` bucket; null until the file is uploaded.
    String? storagePath,
    required DateTime takenAt,
    required PhotoKind kind,
    required int width,
    required int height,
    DateTime? deletedAt,

    /// File on this phone. Never sent to the server.
    @JsonKey(includeFromJson: false, includeToJson: false) String? localPath,
  }) = _Photo;

  factory Photo.fromJson(Map<String, dynamic> json) => _$PhotoFromJson(json);
}
