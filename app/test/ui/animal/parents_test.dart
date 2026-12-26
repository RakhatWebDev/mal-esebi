import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/parents.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  HerdEntry calf(
    String? sire, {
    String? born = '2026-03-01',
    String? number,
    Species species = Species.cattle,
    String? bought,
  }) => HerdEntry(
    id: '$sire-$born-$number',
    tag: '1',
    species: species,
    sex: Sex.male,
    birthDate: born == null ? null : CalendarDate.fromJson(born),
    sireTag: sire,
    sireNo: number,
    purchaseDate: bought == null ? null : CalendarDate.fromJson(bought),
  );

  List<Sire> cattle(List<HerdEntry> herd) => recentSires(herd, Species.cattle);

  test('the father of the youngest goes first, each one once', () {
    expect(
      cattle([
        calf('0508', born: '2025-04-01'),
        calf('Буран', born: '2026-04-01'),
        calf('0508', born: '2026-05-01'),
        calf('0777', born: '2026-02-01'),
      ]).map((sire) => sire.name),
      ['0508', 'Буран', '0777'],
    );
  });

  test('there are not more than fit under the field', () {
    final herd = [for (var i = 1; i <= 9; i++) calf('$i', born: '2026-03-0$i')];
    expect(cattle(herd).map((sire) => sire.name), ['9', '8', '7', '6']);
  });

  test('fathers of calves born on one day stay in one order', () {
    final herd = [calf('0777'), calf('0508')];
    expect(cattle(herd), cattle(herd.reversed.toList()));
  });

  test('a name written in another way is the same bull', () {
    expect(
      cattle([
        calf('буран', born: '2026-04-01'),
        calf('Буран', born: '2026-03-01', number: '12345'),
      ]),
      [(name: 'буран', number: '12345')],
    );
  });

  test('only fathers of animals born here of the same species', () {
    expect(
      cattle([
        calf(null),
        calf('of a sheep', species: Species.sheep),
        calf('of a bought one', bought: '2026-06-01'),
        calf('of one born at an unknown time', born: null),
      ]),
      isEmpty,
    );
  });
}
