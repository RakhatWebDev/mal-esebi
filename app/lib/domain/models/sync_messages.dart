import 'package:freezed_annotation/freezed_annotation.dart';

import 'animal.dart';
import 'codes.dart';
import 'farm.dart';
import 'hay_config.dart';
import 'op.dart';
import 'photo.dart';
import 'weighing.dart';

part 'sync_messages.freezed.dart';
part 'sync_messages.g.dart';

@freezed
abstract class PushRequest with _$PushRequest {
  const factory PushRequest({
    required String farmId,

    /// At most [maxOps], in the order they were made.
    required List<Op> ops,
  }) = _PushRequest;

  factory PushRequest.fromJson(Map<String, dynamic> json) =>
      _$PushRequestFromJson(json);

  static const maxOps = 200;
}

@JsonEnum(valueField: 'code')
enum OpOutcome implements Coded {
  applied('applied'),

  /// Already applied by an earlier try. Same as [applied] for the phone.
  duplicate('duplicate'),
  rejected('rejected');

  const OpOutcome(this.code);
  @override
  final String code;
}

@JsonEnum(valueField: 'code')
enum OpErrorCode implements Coded {
  /// The patch does not match the contract.
  invalid('invalid'),

  /// The role does not allow it, e.g. a worker deletes an animal.
  forbidden('forbidden'),

  /// The row it refers to does not exist on the server.
  notFound('not_found');

  const OpErrorCode(this.code);
  @override
  final String code;
}

@freezed
abstract class OpResult with _$OpResult {
  const factory OpResult({
    required String opId,
    required OpOutcome outcome,

    /// Set only for [OpOutcome.rejected].
    OpErrorCode? error,
  }) = _OpResult;

  factory OpResult.fromJson(Map<String, dynamic> json) =>
      _$OpResultFromJson(json);
}

@freezed
abstract class PushResponse with _$PushResponse {
  const factory PushResponse({
    /// One result for each sent operation, in the same order.
    required List<OpResult> results,
  }) = _PushResponse;

  factory PushResponse.fromJson(Map<String, dynamic> json) =>
      _$PushResponseFromJson(json);
}

@freezed
abstract class PullRequest with _$PullRequest {
  const factory PullRequest({
    required String farmId,

    /// `server_seq` of the previous answer, 0 for the first pull.
    required int since,
  }) = _PullRequest;

  factory PullRequest.fromJson(Map<String, dynamic> json) =>
      _$PullRequestFromJson(json);
}

@freezed
abstract class PullResponse with _$PullResponse {
  const factory PullResponse({
    /// Pass it as `since` next time.
    required int serverSeq,

    /// True when more rows are waiting: pull again right away.
    required bool hasMore,
    required Farm farm,

    /// The whole list each time, so removed members disappear.
    required List<FarmMember> members,

    /// Rows changed after `since`, deleted ones included. A weighing can come
    /// before its animal when they fall on different pages.
    required List<Animal> animals,
    required List<Weighing> weighings,
    required List<Photo> photos,
    HayConfig? hayConfig,
  }) = _PullResponse;

  factory PullResponse.fromJson(Map<String, dynamic> json) =>
      _$PullResponseFromJson(json);
}
