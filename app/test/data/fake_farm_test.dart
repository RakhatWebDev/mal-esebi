import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/providers.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/repositories/weighing_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var now = DateTime.utc(2026, 12, 25, 3);
  late FakeFarm farm;
  setUp(() {
    now = DateTime.utc(2026, 12, 25, 3);
    farm = FakeFarm(now: () => now = now.add(const Duration(seconds: 1)));
  });

  AnimalDraft cow(String tag, {bool isExample = false}) => AnimalDraft(
    tag: tag,
    species: Species.cattle,
    sex: Sex.female,
    isExample: isExample,
  );
  WeighingDraft kg(double kg, int day) =>
      WeighingDraft(date: CalendarDate(2026, 12, day), kg: kg);

  test('the herd shows the latest weighing and follows changes', () async {
    final weights = <double?>[];
    final id = await farm.animals.add(cow('0412'), firstWeighing: kg(400, 20));
    final sub = farm.animals.watchHerd().listen(
      (herd) => weights.add(herd.single.lastWeighing?.kg),
    );
    await farm.weighings.add(id, kg(390, 1)); // An older one entered later.
    final last = await farm.weighings.add(id, kg(415, 25));
    await farm.weighings.delete(last);
    await pumpEventQueue();
    await sub.cancel();
    expect(weights, [400, 400, 415, 400]);
  });

  test('tags are trimmed and never repeat', () async {
    final id = await farm.animals.add(cow(' 0412 '));
    expect((await farm.animals.findByTag('0412 '))?.id, id);
    await expectLater(
      farm.animals.add(cow('0412')),
      throwsA(isA<TagTakenException>()),
    );
    await expectLater(
      farm.animals.add(cow('  ')),
      throwsA(isA<EmptyTagException>()),
    );
    await farm.animals.delete(id);
    await farm.animals.add(cow('0412'));
  });

  test('a batch skips taken tags', () async {
    await farm.animals.add(cow('0401'));
    final result = await farm.animals.addBatch([
      for (final tag in ['0400', '0401', '0402']) cow(tag),
    ]);
    expect((result.added, result.skipped), (2, 1));
  });

  test('an edit does not undo a change from another phone', () async {
    final id = await farm.animals.add(cow('0412'));
    final opened = (await farm.animals.findByTag('0412'))!;
    farm.receive(opened.copyWith(notes: 'from another phone'));
    await farm.animals.edit(
      from: opened,
      to: opened.copyWith(tag: '0413'),
    );
    final saved = (await farm.animals.watchAnimal(id).first)!;
    expect((saved.tag, saved.notes), ('0413', 'from another phone'));
  });

  test('impossible weights are refused', () async {
    final id = await farm.animals.add(cow('1'));
    for (final bad in [0.0, -1.0, 1500.0, double.nan]) {
      await expectLater(
        farm.weighings.add(id, kg(bad, 1)),
        throwsA(isA<InvalidWeightException>()),
      );
    }
  });

  test('examples can be deleted at once', () async {
    await farm.animals.add(cow('1'));
    await farm.animals.add(cow('2', isExample: true));
    expect(await farm.animals.deleteExamples(), 1);
    expect(await farm.animals.watchHerd().first, hasLength(1));
  });

  test('a norm changes only its group', () async {
    await farm.hay.setNorm(AnimalGroup.sheep, 1.8);
    final hay = await farm.hay.watch().first;
    final today = CalendarDate(2026, 12, 25);
    expect(hay.norms.of(AnimalGroup.sheep, today), 1.8);
    expect(hay.norms.of(AnimalGroup.cow, today), 10);
  });

  test('screens get the fakes through the providers', () {
    final container = ProviderContainer(overrides: farm.overrides);
    addTearDown(container.dispose);
    expect(container.read(animalRepositoryProvider), farm.animals);
    expect(container.read(syncServiceProvider), farm.sync);
  });
}
