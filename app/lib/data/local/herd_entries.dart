import 'package:drift/drift.dart';

import '../../domain/models/models.dart';
import '../repositories/animal_repository.dart';
import '../schema/app_database.dart';
import '../schema/converters.dart';

/// The herd in no particular order.
///
/// Finding the last weighing of every animal takes most of the time, so without
/// [withWeighings] it is much faster.
Selectable<HerdEntry> herdEntries(
  AppDatabase db, {
  bool withWeighings = true,
}) => _entries(db, 'a.left_date IS NULL', withWeighings: withWeighings);

/// Animals that left the herd, the last to leave first.
Selectable<HerdEntry> leftEntries(
  AppDatabase db, {
  bool withWeighings = true,
}) => _entries(
  db,
  'a.left_date IS NOT NULL '
  'ORDER BY a.left_date DESC, a.updated_at DESC, a.id DESC',
  withWeighings: withWeighings,
);

/// Reads only the needed columns: loading every avatar would be slow. In plain
/// SQL, because the typed query spends several times longer on turning a
/// thousand rows into objects than on finding them.
Selectable<HerdEntry> _entries(
  AppDatabase db,
  String where, {
  required bool withWeighings,
}) {
  final last = [
    for (final column in db.weighings.$columns)
      ', last.${column.name} AS "last.${column.name}"',
  ].join();
  const join = '''
LEFT JOIN weighings last ON last.id = (
  SELECT id FROM weighings
  WHERE animal_id = a.id AND deleted_at IS NULL
  ORDER BY date DESC, created_at DESC, id DESC
  LIMIT 1
)''';
  return db
      .customSelect(
        '''
SELECT a.id, a.tag, a.tag_temp, a.old_tags, a.species, a.sex, a.birth_date,
  a.birth_approx, a.mother_tag, a.sire_tag, a.sire_no, a.inzh,
  a.registered_date, a.due_date, a.purchase_date, a.left_date, a.left_reason, a.sale_price,
  a.avatar IS NOT NULL AS has_avatar, a.is_example, a.tag_conflict
  ${withWeighings ? last : ''}
FROM animals a
${withWeighings ? join : ''}
WHERE a.deleted_at IS NULL AND $where''',
        readsFrom: {db.animals, if (withWeighings) db.weighings},
      )
      .map((row) => _entry(db, row.data));
}

HerdEntry _entry(AppDatabase db, Map<String, dynamic> row) {
  T read<T>(String column) => row[column] as T;
  bool isTrue(String column) => row[column] == 1;
  CalendarDate? day(String column) => switch (read<String?>(column)) {
    final day? => CalendarDate.fromJson(day),
    null => null,
  };
  return HerdEntry(
    id: read('id'),
    tag: read('tag'),
    tagTemp: isTrue('tag_temp'),
    oldTags: const TextListConverter().fromSql(read('old_tags')),
    species: const CodeConverter(Species.values).fromSql(read('species')),
    sex: const CodeConverter(Sex.values).fromSql(read('sex')),
    birthDate: day('birth_date'),
    birthApprox: isTrue('birth_approx'),
    motherTag: read('mother_tag'),
    sireTag: read('sire_tag'),
    sireNo: read('sire_no'),
    inzh: read('inzh'),
    registeredDate: day('registered_date'),
    dueDate: day('due_date'),
    purchaseDate: day('purchase_date'),
    leftDate: day('left_date'),
    leftReason: switch (read<String?>('left_reason')) {
      final reason? => const CodeConverter(LeftReason.values).fromSql(reason),
      null => null,
    },
    salePrice: read('sale_price'),
    hasAvatar: isTrue('has_avatar'),
    isExample: isTrue('is_example'),
    tagConflict: isTrue('tag_conflict'),
    lastWeighing: row['last.id'] == null
        ? null
        : db.weighings.map(row, tablePrefix: 'last'),
  );
}
