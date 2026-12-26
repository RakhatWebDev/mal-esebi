import 'package:drift/drift.dart';

import '../../domain/models/models.dart';
import '../repositories/animal_repository.dart';
import '../schema/app_database.dart';
import '../schema/converters.dart';
import 'local_store.dart';
import 'local_weighing_repository.dart';
import 'rows.dart';

class LocalAnimalRepository implements AnimalRepository {
  LocalAnimalRepository(this._store);

  final LocalStore _store;
  AppDatabase get _db => _store.db;

  /// Fields that [edit] may change. The server sets the others itself or, like
  /// `left_date`, they have their own method. An example stays an example:
  /// what was saved about it before was not sent.
  static const _editable = {
    'tag',
    'tag_temp',
    'species',
    'sex',
    'breed',
    'birth_date',
    'birth_approx',
    'mother_tag',
    'sire_tag',
    'sire_no',
    'inzh',
    'registered_date',
    'ibspr_no',
    'due_date',
    'purchase_date',
    'breeding_status',
    'photo_id',
    'avatar',
    'notes',
  };

  @override
  Stream<List<HerdEntry>> watchHerd() => _watchEntries('a.left_date IS NULL');

  @override
  Stream<List<HerdEntry>> watchLeft() => _watchEntries(
    'a.left_date IS NOT NULL '
    'ORDER BY a.left_date DESC, a.updated_at DESC, a.id DESC',
  );

  /// Reads only the needed columns: loading every avatar would be slow. In
  /// plain SQL, because the typed query spends several times longer on turning
  /// a thousand rows into objects than on finding them.
  Stream<List<HerdEntry>> _watchEntries(String where) {
    final last = [
      for (final column in _db.weighings.$columns)
        'last.${column.name} AS "last.${column.name}"',
    ].join(', ');
    return _db
        .customSelect(
          '''
SELECT a.id, a.tag, a.tag_temp, a.old_tags, a.species, a.sex, a.birth_date,
  a.birth_approx, a.mother_tag, a.sire_tag, a.sire_no, a.inzh, a.due_date,
  a.purchase_date, a.left_date, a.left_reason, a.sale_price,
  a.avatar IS NOT NULL AS has_avatar, a.is_example, a.tag_conflict, $last
FROM animals a
LEFT JOIN weighings last ON last.id = (
  SELECT id FROM weighings
  WHERE animal_id = a.id AND deleted_at IS NULL
  ORDER BY date DESC, created_at DESC, id DESC
  LIMIT 1
)
WHERE a.deleted_at IS NULL AND $where''',
          readsFrom: {_db.animals, _db.weighings},
        )
        .watch()
        .map((rows) => [for (final row in rows) _entry(row.data)]);
  }

  HerdEntry _entry(Map<String, dynamic> row) {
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
          : _db.weighings.map(row, tablePrefix: 'last'),
    );
  }

  @override
  Stream<Animal?> watchAnimal(String id) =>
      (_kept()..where((a) => a.id.equals(id))).watchSingleOrNull();

  // Two animals can have the same tag after a sync, so the oldest is taken.
  @override
  Future<Animal?> findByTag(String tag) =>
      (_inHerd()
            ..where((a) => a.tag.equals(tag.trim()))
            ..orderBy([(a) => OrderingTerm.asc(a.id)])
            ..limit(1))
          .getSingleOrNull();

  @override
  Future<String?> avatar(String id) =>
      (_db.selectOnly(_db.animals)
            ..addColumns([_db.animals.avatar])
            ..where(_db.animals.id.equals(id)))
          .map((row) => row.read(_db.animals.avatar))
          .getSingleOrNull();

  @override
  Future<String> add(AnimalDraft draft, {WeighingDraft? firstWeighing}) =>
      _store.write((write) async {
        final animal = _newAnimal(write, draft);
        await _requireFreeTag(animal.tag);
        await _insert(write, [animal]);
        if (firstWeighing != null) {
          await insertWeighing(_db, write, animal.id, firstWeighing);
        }
        return animal.id;
      });

  @override
  Future<BatchResult> addBatch(List<AnimalDraft> drafts) async {
    if (drafts.length > AnimalRepository.maxBatch) {
      throw ArgumentError.value(drafts.length, 'drafts.length');
    }
    return _store.write((write) async {
      final animals = [for (final draft in drafts) _newAnimal(write, draft)];
      final taken = {
        for (final a
            in await (_inHerd()
                  ..where((a) => a.tag.isIn([for (final a in animals) a.tag])))
                .get())
          a.tag,
      };
      final added = [
        for (final animal in animals)
          if (taken.add(animal.tag)) animal,
      ];
      await _insert(write, added);
      return BatchResult(
        added: added.length,
        skipped: drafts.length - added.length,
      );
    });
  }

  @override
  Future<void> edit({required Animal from, required Animal to}) async {
    if (from.id != to.id) throw ArgumentError.value(to.id, 'to.id', from.id);
    final trimmed = to.copyWith(tag: _trimmedTag(to.tag));
    final patch = changedFields(from.toJson(), trimmed.toJson())
      ..removeWhere((field, _) => !_editable.contains(field));
    if (patch.isEmpty) return;
    await _store.write((write) async {
      final current = await (_db.select(
        _db.animals,
      )..where((a) => a.id.equals(to.id))).getSingle();
      // Several animals that left can have the same tag.
      if (patch.containsKey('tag') && current.isInHerd) {
        await _requireFreeTag(trimmed.tag, except: to.id);
      }
      await _change(write, current, patch);
    });
  }

  @override
  Future<void> setTag(
    String id,
    String tag, {
    String? inzh,
    CalendarDate? registeredDate,
  }) => _store.write((write) async {
    final newTag = _trimmedTag(tag);
    await _requireFreeTag(newTag, except: id);
    await _update(
      write,
      id,
      (animal) => animal
          .withTag(newTag, isTemporary: false)
          .copyWith(
            inzh: inzh ?? animal.inzh,
            registeredDate: registeredDate ?? animal.registeredDate,
          ),
    );
  });

  @override
  Future<void> setDueDate(String id, CalendarDate? day) => _store.write(
    (write) => _update(
      write,
      id,
      (animal) => animal.copyWith(dueDate: day?.firstOfMonth),
    ),
  );

  @override
  Future<void> leave(
    String id, {
    required CalendarDate date,
    required LeftReason reason,
    int? salePrice,
    double? kg,
  }) {
    if (salePrice != null) RangeError.checkNotNegative(salePrice, 'salePrice');
    return _store.write((write) async {
      await _update(
        write,
        id,
        (animal) => animal.copyWith(
          leftDate: date,
          leftReason: reason,
          salePrice: reason == LeftReason.sold ? salePrice : null,
        ),
        together: const {'left_date', 'left_reason'},
      );
      if (kg == null) return;
      await insertWeighing(_db, write, id, WeighingDraft(date: date, kg: kg));
    });
  }

  @override
  Future<void> returnToHerd(String id, {String? tag}) => _store.write((
    write,
  ) async {
    final animal = await (_kept()..where((a) => a.id.equals(id))).getSingle();
    final newTag = _trimmedTag(tag ?? animal.tag);
    await _requireFreeTag(newTag, except: id);
    await _update(
      write,
      id,
      (animal) => animal
          .withTag(newTag, isTemporary: animal.tagTemp)
          .copyWith(leftDate: null, leftReason: null, salePrice: null),
    );
  });

  @override
  Future<void> delete(String id) => _store.write((write) async {
    final animal = await (_kept()..where((a) => a.id.equals(id)))
        .getSingleOrNull();
    if (animal != null) await _delete(write, animal);
  });

  @override
  Future<int> deleteExamples() => _store.write((write) async {
    final examples = await (_kept()..where((a) => a.isExample)).get();
    for (final animal in examples) {
      await _delete(write, animal);
    }
    return examples.length;
  });

  SimpleSelectStatement<$AnimalsTable, Animal> _kept() =>
      _db.select(_db.animals)..where((a) => a.deletedAt.isNull());

  SimpleSelectStatement<$AnimalsTable, Animal> _inHerd() =>
      _db.select(_db.animals)..where(_isInHerd);

  static Expression<bool> _isInHerd($AnimalsTable a) =>
      a.deletedAt.isNull() & a.leftDate.isNull();

  String _trimmedTag(String raw) {
    final tag = raw.trim();
    if (tag.isEmpty) throw const EmptyTagException();
    return tag;
  }

  Future<void> _requireFreeTag(String tag, {String? except}) async {
    final taken = _inHerd()..where((a) => a.tag.equals(tag));
    if (except != null) taken.where((a) => a.id.equals(except).not());
    if ((await taken.get()).isNotEmpty) throw TagTakenException(tag);
  }

  Animal _newAnimal(LocalWrite write, AnimalDraft draft) {
    final animal = Animal(
      id: newId(),
      farmId: write.farmId,
      tag: _trimmedTag(draft.tag),
      tagTemp: draft.tagTemp,
      species: draft.species,
      sex: draft.sex,
      breed: draft.breed,
      birthDate: draft.birthDate,
      birthApprox: draft.birthApprox,
      motherTag: draft.motherTag,
      sireTag: draft.sireTag,
      sireNo: draft.sireNo,
      inzh: draft.inzh,
      registeredDate: draft.registeredDate,
      ibsprNo: draft.ibsprNo,
      dueDate: draft.dueDate?.firstOfMonth,
      purchaseDate: draft.purchaseDate,
      notes: draft.notes,
      isExample: draft.isExample,
      updatedAt: write.now,
      updatedBy: write.userId,
    );
    return animal.copyWith(
      fieldTs: {for (final field in _filled(animal).keys) field: write.now},
    );
  }

  Map<String, dynamic> _filled(Animal animal) => animal.toJson()
    ..removeWhere(
      (field, value) => value == null || !_editable.contains(field),
    );

  Future<void> _insert(LocalWrite write, List<Animal> animals) async {
    await _db.batch(
      (batch) =>
          batch.insertAll(_db.animals, [for (final a in animals) a.toRow()]),
    );
    await write.queueAll(OpEntity.animals, {
      for (final a in animals)
        if (!a.isExample) a.id: _filled(a),
    });
  }

  Future<void> _delete(LocalWrite write, Animal animal) =>
      _change(write, animal, {'deleted_at': write.now.toIso8601String()});

  /// Saves what [change] does to the animal, if anything.
  ///
  /// When one of the fields [together] changes, all of them are sent: their
  /// values must win or lose at the same time.
  Future<void> _update(
    LocalWrite write,
    String id,
    Animal Function(Animal animal) change, {
    Set<String> together = const {},
  }) async {
    final current = await (_kept()..where((a) => a.id.equals(id))).getSingle();
    final after = change(current).toJson();
    final patch = changedFields(current.toJson(), after);
    if (patch.isEmpty) return;
    if (patch.keys.any(together.contains)) {
      patch.addAll({for (final field in together) field: after[field]});
    }
    await _change(write, current, patch);
  }

  Future<void> _change(
    LocalWrite write,
    Animal current,
    Map<String, dynamic> patch,
  ) async {
    final at = write.timeFor(patch.keys, current.fieldTs);
    final changed = Animal.fromJson({...current.toJson(), ...patch}).copyWith(
      fieldTs: {...current.fieldTs, for (final field in patch.keys) field: at},
      updatedAt: write.now,
      updatedBy: write.userId,
    );
    await _db.update(_db.animals).replace(changed.toRow());
    if (changed.isExample) return;
    await write.queue(OpEntity.animals, changed.id, patch, at: at);
  }
}
