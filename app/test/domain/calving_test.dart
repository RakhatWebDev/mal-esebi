import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/calving.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('expected calvings by month, the earliest first', () {
    final plan = dueByMonth([
      entry('20', due: '2027-04-01'),
      entry('1'),
      entry('3', due: '2026-11-01'),
      entry('9', due: '2027-04-01'),
      entry('5', due: '2027-01-01'),
    ]);
    expect(plan.keys, [
      day('2026-11-01'),
      day('2027-01-01'),
      day('2027-04-01'),
    ]);
    expect(plan.values.map((herd) => [for (final e in herd) e.tag]), [
      ['3'],
      ['5'],
      ['9', '20'],
    ]);
  });

  test('a day in the middle belongs to its month', () {
    final plan = dueByMonth([
      entry('1', due: '2027-04-18'),
      entry('2', due: '2027-04-01'),
    ]);
    expect(plan.keys.single, day('2027-04-01'));
    expect(plan.values.single, hasLength(2));
  });

  group('after a birth nobody is expected any more', () {
    Animal calf({
      String? mother = '0412',
      String? born = '2027-04-10',
      Species species = Species.cattle,
      bool approx = false,
      bool example = false,
      String? bought,
    }) => Animal(
      id: 'calf',
      farmId: 'farm',
      tag: 'calf',
      species: species,
      sex: Sex.male,
      motherTag: mother,
      birthDate: born == null ? null : day(born),
      birthApprox: approx,
      purchaseDate: bought == null ? null : day(bought),
      isExample: example,
      updatedAt: DateTime.utc(2027),
    );
    Set<String> calved(
      List<Animal> calves,
      List<HerdEntry> herd, {
      List<HerdEntry> left = const [],
    }) => mothersThatCalved(calves, herd: herd, left: left);

    final mother = entry('0412', due: '2027-04-01');

    test('from the mother', () {
      expect(calved([calf()], [mother, entry('7', due: '2027-04-01')]), {
        '0412',
      });
    });

    test('from every mother of a list', () {
      final herd = [mother, entry('7', due: '2027-05-01'), entry('8')];
      expect(calved([calf(), calf(mother: '7'), calf(mother: '8')], herd), {
        '0412',
        '7',
      });
    });

    test('also by an old tag and when the mother has left', () {
      expect(
        calved(
          [calf()],
          [],
          left: [
            entry(
              '9',
              oldTags: ['0412'],
              due: '2027-04-01',
              left: '2027-04-11',
            ),
          ],
        ),
        {'9'},
      );
    });

    test('when it was earlier or later than expected', () {
      expect(calved([calf(born: '2027-01-15')], [mother]), {'0412'});
      expect(calved([calf(born: '2027-08-15')], [mother]), {'0412'});
    });

    // An animal from a list or a calf of last year.
    test('unless it was before this pregnancy', () {
      expect(calved([calf(born: '2026-07-02')], [mother]), {'0412'});
      expect(calved([calf(born: '2026-07-01')], [mother]), isEmpty);
      expect(calved([calf(born: '2024-04-01')], [mother]), isEmpty);
    });

    test('and a pregnancy of a sheep is shorter', () {
      final ewe = entry('0412', species: Species.sheep, due: '2027-04-01');
      expect(calved([calf(born: '2026-11-02')], [ewe]), {'0412'});
      expect(calved([calf(born: '2026-11-01')], [ewe]), isEmpty);
    });

    test('unless the date of birth or the mother is unknown', () {
      expect(calved([calf(born: null)], [mother]), isEmpty);
      expect(calved([calf(mother: null)], [mother]), isEmpty);
      expect(calved([calf(mother: '7')], [mother]), isEmpty);
    });

    // From a list that has only the year.
    test('unless the date of birth is approximate', () {
      expect(calved([calf(approx: true)], [mother]), isEmpty);
    });

    test('unless it is an example', () {
      expect(calved([calf(example: true)], [mother]), isEmpty);
    });

    // Its mother has the same tag on another farm.
    test('unless it was bought', () {
      expect(calved([calf(bought: '2027-05-01')], [mother]), isEmpty);
    });

    test('unless two of them could be the mother', () {
      HerdEntry twin(String id, {String? due}) => HerdEntry(
        id: id,
        tag: '0412',
        species: Species.cattle,
        sex: Sex.female,
        dueDate: due == null ? null : day(due),
      );
      final both = [twin('a', due: '2027-04-01'), twin('b', due: '2027-05-01')];
      expect(calved([calf()], both), isEmpty);
      expect(calved([calf()], [twin('a', due: '2027-04-01'), twin('b')]), {
        'a',
      });
    });
  });
}
