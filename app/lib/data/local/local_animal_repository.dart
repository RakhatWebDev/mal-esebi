import 'package:drift/drift.dart';

import '../../domain/calving.dart';
import '../../domain/completion.dart';
import '../../domain/models/models.dart';
import '../repositories/animal_repository.dart';
import '../schema/app_database.dart';
import 'herd_entries.dart';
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
  Stream<List<HerdEntry>> watchHerd() => herdEntries(_db).watch();

  @override
  Stream<List<HerdEntry>> watchLeft() => leftEntries(_db).watch();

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
    _checkBatch(drafts.length);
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
      // Only the animals of a list have mothers here.
      await _insert(write, added, isFromList: true);
      return BatchResult(
        added: added.length,
        skipped: drafts.length - added.length,
      );
    });
  }

  @override
  Future<int> completeBatch(Map<String, AnimalDraft> found) async {
    _checkBatch(found.length);
    return _store.write((write) async {
      final cards =
          await (_inHerd()
                ..where((a) => a.id.isIn(found.keys) & a.isExample.not()))
              .get();
      var changed = 0;
      for (final card in cards) {
        final patch = _patch(
          card,
          completed(card, found[card.id]!),
          together: _birth,
        );
        // A date takes the place of another one, and the rest goes to empty
        // fields, so they have different times.
        final birth = {
          for (final MapEntry(:key, :value) in patch.entries)
            if (_birth.contains(key)) key: value,
        };
        patch.removeWhere((field, _) => birth.containsKey(field));
        var current = card;
        for (final part in [birth, patch]) {
          if (part.isEmpty) continue;
          current = await _change(
            write,
            current,
            part,
            at: write.timeBeforePeople(part.keys, card.fieldTs),
          );
        }
        if (current != card) changed++;
      }
      return changed;
    });
  }

  /// They win or lose at the same time. Otherwise an exact date could stay
  /// marked as approximate by a change from another phone.
  static const _birth = {'birth_date', 'birth_approx'};

  @override
  Future<void> edit({required Animal from, required Animal to}) async {
    if (from.id != to.id) throw ArgumentError.value(to.id, 'to.id', from.id);
    final trimmed = to.copyWith(tag: _trimmedTag(to.tag));
    final patch = _patch(from, trimmed, together: _birth)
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

  Future<void> _insert(
    LocalWrite write,
    List<Animal> animals, {
    bool isFromList = false,
  }) async {
    await _db.batch(
      (batch) =>
          batch.insertAll(_db.animals, [for (final a in animals) a.toRow()]),
    );
    await write.queueAll(OpEntity.animals, {
      for (final a in animals)
        if (!a.isExample) a.id: _filled(a),
    });
    await _clearDueDates(write, animals, isFromList: isFromList);
  }

  /// Nobody is expected any more from the mothers of the new [animals].
  Future<void> _clearDueDates(
    LocalWrite write,
    List<Animal> animals, {
    required bool isFromList,
  }) async {
    if (animals.every((animal) => animal.motherTag == null)) return;
    final calved = mothersThatCalved(
      animals,
      herd: await herdEntries(_db, withWeighings: false).get(),
      left: await leftEntries(_db, withWeighings: false).get(),
    );
    for (final id in calved) {
      await _update(
        write,
        id,
        (mother) => mother.copyWith(dueDate: null),
        isFromList: isFromList,
      );
    }
  }

  Future<void> _delete(LocalWrite write, Animal animal) =>
      _change(write, animal, {'deleted_at': write.now.toIso8601String()});

  void _checkBatch(int count) {
    if (count > AnimalRepository.maxBatch) throw ArgumentError.value(count);
  }

  /// Saves what [change] does to the animal, see [_save].
  Future<void> _update(
    LocalWrite write,
    String id,
    Animal Function(Animal animal) change, {
    Set<String> together = const {},
    bool isFromList = false,
  }) async {
    final current = await (_kept()..where((a) => a.id.equals(id))).getSingle();
    final patch = _patch(current, change(current), together: together);
    if (patch.isEmpty) return;
    final at = isFromList
        ? write.timeBeforePeople(patch.keys, current.fieldTs)
        : null;
    await _change(write, current, patch, at: at);
  }

  /// The difference between [before] and [after].
  ///
  /// When one of the fields [together] changes, all of them are sent: their
  /// values must win or lose at the same time.
  Map<String, dynamic> _patch(
    Animal before,
    Animal after, {
    required Set<String> together,
  }) {
    final fields = after.toJson();
    final patch = changedFields(before.toJson(), fields);
    if (patch.keys.any(together.contains)) {
      patch.addAll({for (final field in together) field: fields[field]});
    }
    return patch;
  }

  /// Returns the animal with this [patch]. The time of the change is now,
  /// unless it is given.
  Future<Animal> _change(
    LocalWrite write,
    Animal current,
    Map<String, dynamic> patch, {
    DateTime? at,
  }) async {
    at ??= write.timeFor(patch.keys, current.fieldTs);
    final changed = Animal.fromJson({...current.toJson(), ...patch}).copyWith(
      fieldTs: {...current.fieldTs, for (final field in patch.keys) field: at},
      updatedAt: write.now,
      updatedBy: write.userId,
    );
    await _db.update(_db.animals).replace(changed.toRow());
    if (!changed.isExample) {
      await write.queue(OpEntity.animals, changed.id, patch, at: at);
    }
    return changed;
  }
}
