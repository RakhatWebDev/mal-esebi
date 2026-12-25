import 'package:app/domain/groups.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('thresholds come from the farm settings', () {
    const late = FarmSettings(
      calfUntilMonths: 6,
      steerUntilMonths: 18,
      heiferUntilMonths: 36,
    );
    AnimalGroup group(Sex sex, String born) =>
        groupOf(entry('1', sex: sex, born: born), today, late);

    expect(group(Sex.male, '2026-06-26'), AnimalGroup.calf);
    expect(group(Sex.male, '2026-06-25'), AnimalGroup.steer);
    expect(group(Sex.male, '2025-06-25'), AnimalGroup.bull);
    expect(group(Sex.female, '2023-12-26'), AnimalGroup.heifer);
    expect(group(Sex.female, '2023-12-25'), AnimalGroup.cow);
  });

  test('the card of an animal shows the same group as the list', () {
    final animal = Animal(
      id: '1',
      farmId: 'farm',
      tag: '1',
      species: Species.cattle,
      sex: Sex.male,
      birthDate: day('2025-12-25'),
      updatedAt: DateTime.utc(2026),
    );
    expect(groupOfAnimal(animal, today, settings), AnimalGroup.steer);
  });
}
