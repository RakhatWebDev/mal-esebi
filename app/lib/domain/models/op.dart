import 'package:freezed_annotation/freezed_annotation.dart';

import 'codes.dart';
import 'utc_date_time.dart';

part 'op.freezed.dart';
part 'op.g.dart';

/// What an [Op] changes. The code is the table name.
@JsonEnum(valueField: 'code')
enum OpEntity implements Coded {
  farms('farms'),
  animals('animals'),
  weighings('weighings'),
  photos('photos'),
  hayConfig('hay_config');

  const OpEntity(this.code);
  @override
  final String code;
}

@JsonEnum(valueField: 'code')
enum OpStatus implements Coded {
  /// Waits for the network.
  pending('pending'),

  /// Sent, no answer yet. Goes back to [pending] when the app restarts.
  sent('sent'),

  /// The server refused it, see [Op.error].
  failed('failed');

  const OpStatus(this.code);
  @override
  final String code;
}

/// One change, written in the same transaction as the row it changes.
///
/// Accepted operations are removed from the phone.
@freezed
abstract class Op with _$Op {
  @JsonSerializable(converters: [UtcDateTimeConverter()])
  const factory Op({
    required String opId,
    required OpEntity entity,

    /// Row id; the farm id for [OpEntity.farms] and [OpEntity.hayConfig].
    required String entityId,

    /// Changed fields only, by column name. All fields for a new row.
    required Map<String, dynamic> patch,
    required DateTime clientTs,
    required String deviceId,

    /// Order of sending on this phone.
    @JsonKey(includeFromJson: false, includeToJson: false) int? seq,
    @JsonKey(includeFromJson: false, includeToJson: false)
    @Default(OpStatus.pending)
    OpStatus status,
    @JsonKey(includeFromJson: false, includeToJson: false) String? error,
  }) = _Op;

  factory Op.fromJson(Map<String, dynamic> json) => _$OpFromJson(json);
}
