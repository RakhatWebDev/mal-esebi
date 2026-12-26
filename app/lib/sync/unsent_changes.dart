import '../domain/models/models.dart';

/// Changes of this phone that the server does not have yet, refused ones too.
///
/// Each method takes a row of the server and makes the changes again over it.
class UnsentChanges {
  /// [ops] in the order they were made.
  UnsentChanges(Iterable<Op> ops) {
    for (final op in ops) {
      (_byRow[(op.entity, op.entityId)] ??= []).add(op);
    }
  }

  final _byRow = <(OpEntity, String), List<Op>>{};

  Farm farm(Farm row) =>
      _over(OpEntity.farms, row.id, row, row.toJson, Farm.fromJson);

  Animal animal(Animal row) =>
      _over(OpEntity.animals, row.id, row, row.toJson, Animal.fromJson);

  Weighing weighing(Weighing row) =>
      _over(OpEntity.weighings, row.id, row, row.toJson, Weighing.fromJson);

  Photo photo(Photo row) =>
      _over(OpEntity.photos, row.id, row, row.toJson, Photo.fromJson);

  HayConfig hayConfig(HayConfig row) => _over(
    OpEntity.hayConfig,
    row.farmId,
    row,
    row.toJson,
    HayConfig.fromJson,
  );

  T _over<T>(
    OpEntity entity,
    String id,
    T row,
    Map<String, dynamic> Function() toJson,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    final ops = _byRow[(entity, id)];
    return ops == null ? row : fromJson(_changed(toJson(), ops));
  }
}

/// A changed field gets the later of the two times: the next change on this
/// phone has to win over both values, also when the clock is behind.
Map<String, dynamic> _changed(Map<String, dynamic> row, List<Op> ops) {
  final result = {...row};
  final times = {...?row['field_ts'] as Map<String, dynamic>?};
  void touch(String field, DateTime at) {
    final last = times[field] as String?;
    if (last == null || at.isAfter(DateTime.parse(last))) {
      times[field] = at.toUtc().toIso8601String();
    }
  }

  for (final op in ops) {
    for (final MapEntry(key: field, :value) in op.patch.entries) {
      if (value is Map<String, dynamic>) {
        // Settings, norms and the like: a patch has only the changed keys.
        result[field] = {...?result[field] as Map<String, dynamic>?, ...value};
        for (final name in value.keys) {
          touch('$field.$name', op.clientTs);
        }
      } else {
        result[field] = value;
        touch(field, op.clientTs);
      }
    }
  }
  return {...result, 'field_ts': times};
}
