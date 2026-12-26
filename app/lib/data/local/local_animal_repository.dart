import 'package:drift/drift.dart';

import '../../domain/models/models.dart';
import '../repositories/animal_repository.dart';
import '../schema/app_database.dart';
import 'local_store.dart';
import 'local_weighing_repository.dart';
import 'rows.dart';

class LocalAnimalRepository implements AnimalRepository {
  LocalAnimalRepository(this._store);

  final LocalStore _store;
  AppDatabase get _db => _store.db;

  /// Fields that [edit] may change. The server sets the others itself or, like
  /// `deleted_at`, they have their own method. An example stays an example:
  /// what was saved about it before was not sent.
  static const _editable = {
    'tag',
    'species',
    'sex',
    'breed',
    'birth_date',
    'birth_approx',
    'mother_tag',
    'inzh',
    'purchase_date',
    'sale_date',
    'breeding_status',
    'photo_id',
    'avatar',
    'notes',
  };

  @override
  Stream<List<HerdEntry>> watchHerd() {
    final a = _db.animals;
    final last = _db.alias(_db.weighings, 'last');
    final w = _db.alias(_db.weighings, 'w');
    final lastId = _db.selectOnly(w)
      ..addColumns([w.id])
      ..where(w.animalId.equalsExp(a.id) & w.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.desc(w.date),
        OrderingTerm.desc(w.createdAt),
        OrderingTerm.desc(w.id),
      ])
      ..limit(1);
    final hasAvatar = a.avatar.isNotNull();
    // Only the needed columns: reading every avatar would be slow.
    final query =
        _db.selectOnly(a).join([
            leftOuterJoin(
              last,
              last.id.equalsExp(subqueryExpression<String>(lastId)),
              useColumns: true,
            ),
          ])
          ..addColumns([
            a.id,
            a.tag,
            a.species,
            a.sex,
            a.birthDate,
            a.birthApprox,
            a.isExample,
            a.tagConflict,
            hasAvatar,
          ])
          ..where(a.deletedAt.isNull());
    return query
        .map(
          (row) => HerdEntry(
            id: row.read(a.id)!,
            tag: row.read(a.tag)!,
            species: row.readWithConverter(a.species)!,
            sex: row.readWithConverter(a.sex)!,
            birthDate: row.readWithConverter<CalendarDate?, String>(
              a.birthDate,
            ),
            birthApprox: row.read(a.birthApprox)!,
            hasAvatar: row.read(hasAvatar)!,
            isExample: row.read(a.isExample)!,
            tagConflict: row.read(a.tagConflict)!,
            lastWeighing: row.readTableOrNull(last),
          ),
        )
        .watch();
  }

  @override
  Stream<Animal?> watchAnimal(String id) =>
      (_live()..where((a) => a.id.equals(id))).watchSingleOrNull();

  // Two animals can have the same tag after a sync, so the oldest is taken.
  @override
  Future<Animal?> findByTag(String tag) =>
      (_live()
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
            in await (_live()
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
      if (patch.containsKey('tag')) {
        await _requireFreeTag(trimmed.tag, except: to.id);
      }
      final current = await (_db.select(
        _db.animals,
      )..where((a) => a.id.equals(to.id))).getSingle();
      await _change(write, current, patch);
    });
  }

  @override
  Future<void> delete(String id) => _store.write((write) async {
    final animal = await (_live()..where((a) => a.id.equals(id)))
        .getSingleOrNull();
    if (animal != null) await _delete(write, animal);
  });

  @override
  Future<int> deleteExamples() => _store.write((write) async {
    final examples = await (_live()..where((a) => a.isExample)).get();
    for (final animal in examples) {
      await _delete(write, animal);
    }
    return examples.length;
  });

  SimpleSelectStatement<$AnimalsTable, Animal> _live() =>
      _db.select(_db.animals)..where((a) => a.deletedAt.isNull());

  String _trimmedTag(String raw) {
    final tag = raw.trim();
    if (tag.isEmpty) throw const EmptyTagException();
    return tag;
  }

  Future<void> _requireFreeTag(String tag, {String? except}) async {
    final taken = _live()..where((a) => a.tag.equals(tag));
    if (except != null) taken.where((a) => a.id.equals(except).not());
    if ((await taken.get()).isNotEmpty) throw TagTakenException(tag);
  }

  Animal _newAnimal(LocalWrite write, AnimalDraft draft) {
    final animal = Animal(
      id: newId(),
      farmId: write.farmId,
      tag: _trimmedTag(draft.tag),
      species: draft.species,
      sex: draft.sex,
      breed: draft.breed,
      birthDate: draft.birthDate,
      birthApprox: draft.birthApprox,
      motherTag: draft.motherTag,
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
