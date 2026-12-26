import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/repositories/farm_repository.dart';
import 'package:app/data/repositories/hay_repository.dart';
import 'package:app/data/repositories/weighing_repository.dart';
import 'package:app/domain/models/models.dart';

import 'sample_farm.dart';

/// Has no space left: shows its records, but nothing more can be saved.
class FullPhone extends FakeFarm {
  FullPhone() : super(now: () => noon);

  late final _animals = _Animals(super.animals);
  late final _weighings = _Weighings(weighingsBefore);
  late final _hay = _Hay(super.hay);
  late final _farm = _Farm(super.farm);

  /// To fill the phone before a test.
  WeighingRepository get weighingsBefore => super.weighings;

  @override
  AnimalRepository get animals => _animals;

  @override
  WeighingRepository get weighings => _weighings;

  @override
  HayRepository get hay => _hay;

  @override
  FarmRepository get farm => _farm;
}

Never _full() => throw StateError('Disk full');

class _Animals implements AnimalRepository {
  _Animals(this._saved);

  final AnimalRepository _saved;

  @override
  Stream<List<HerdEntry>> watchHerd() => _saved.watchHerd();

  @override
  Stream<List<HerdEntry>> watchLeft() => _saved.watchLeft();

  @override
  Stream<Animal?> watchAnimal(String id) => _saved.watchAnimal(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => _full();
}

class _Weighings implements WeighingRepository {
  _Weighings(this._saved);

  final WeighingRepository _saved;

  @override
  Stream<List<Weighing>> watchHistory(String animalId) =>
      _saved.watchHistory(animalId);

  @override
  Stream<List<Weighing>> watchDay(CalendarDate day) => _saved.watchDay(day);

  @override
  dynamic noSuchMethod(Invocation invocation) => _full();
}

class _Hay implements HayRepository {
  _Hay(this._saved);

  final HayRepository _saved;

  @override
  Stream<HayConfig> watch() => _saved.watch();

  @override
  dynamic noSuchMethod(Invocation invocation) => _full();
}

class _Farm implements FarmRepository {
  _Farm(this._saved);

  final FarmRepository _saved;

  @override
  Stream<Farm> watch() => _saved.watch();

  @override
  Stream<List<FarmMember>> watchMembers() => _saved.watchMembers();

  @override
  dynamic noSuchMethod(Invocation invocation) => _full();
}
