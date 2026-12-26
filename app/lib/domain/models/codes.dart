import 'package:json_annotation/json_annotation.dart';

/// An enum whose [code] is stored in SQLite, in Postgres and in sync JSON.
abstract interface class Coded {
  String get code;
}

@JsonEnum(valueField: 'code')
enum Species implements Coded {
  cattle('cattle'),
  sheep('sheep');

  const Species(this.code);
  @override
  final String code;
}

@JsonEnum(valueField: 'code')
enum Sex implements Coded {
  female('f'),
  male('m');

  const Sex(this.code);
  @override
  final String code;
}

/// Why an animal is no longer in the herd.
@JsonEnum(valueField: 'code')
enum LeftReason implements Coded {
  sold('sold'),
  slaughtered('slaughtered'),
  died('died'),
  lost('lost');

  const LeftReason(this.code);
  @override
  final String code;
}

@JsonEnum(valueField: 'code')
enum WeighingSource implements Coded {
  /// Farm scales.
  scale('scale'),

  /// Lidar measurement on an iPhone Pro. Always has a range.
  photo('photo'),

  /// Judged by eye.
  manualEstimate('manual_estimate');

  const WeighingSource(this.code);
  @override
  final String code;
}

@JsonEnum(valueField: 'code')
enum PhotoKind implements Coded {
  side('side'),
  back('back'),
  depth('depth');

  const PhotoKind(this.code);
  @override
  final String code;
}

@JsonEnum(valueField: 'code')
enum MemberRole implements Coded {
  owner('owner'),
  worker('worker');

  const MemberRole(this.code);
  @override
  final String code;
}

/// Groups in the order in which screens show them.
@JsonEnum(valueField: 'code')
enum AnimalGroup implements Coded {
  cow('cow'),
  bull('bull'),
  heifer('heifer'),
  steer('steer'),
  calf('calf'),
  sheep('sheep');

  const AnimalGroup(this.code);
  @override
  final String code;
}
