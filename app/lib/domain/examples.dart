import '../data/repositories/animal_repository.dart';
import 'age.dart';
import 'models/models.dart';

/// An example animal with its weighings, the oldest first.
typedef Example = ({AnimalDraft animal, List<WeighingDraft> weighings});

/// A small herd to look around the app with. Something in it needs weighing,
/// some ages are approximate and every group is there.
List<Example> exampleHerd(CalendarDate today) {
  Example example(
    String tag,
    Sex sex, {
    Species species = Species.cattle,
    int years = 0,
    int months = 0,
    bool approx = false,
    // Days ago and kilograms.
    List<(int, double)> weighed = const [],
  }) => (
    animal: AnimalDraft(
      tag: tag,
      species: species,
      sex: sex,
      birthDate: birthFromApproxAge(years: years, months: months, today: today),
      birthApprox: approx,
      isExample: true,
    ),
    weighings: [
      for (final (daysAgo, kg) in weighed)
        WeighingDraft(date: today.addDays(-daysAgo), kg: kg),
    ],
  );

  return [
    example(
      '9001',
      Sex.female,
      years: 6,
      months: 3,
      weighed: [(74, 501), (12, 524)],
    ),
    example(
      '9002',
      Sex.female,
      years: 5,
      approx: true,
      weighed: [(108, 470), (45, 498.5)],
    ),
    example('9003', Sex.female, years: 4, months: 2),
    example(
      '9004',
      Sex.male,
      years: 4,
      months: 7,
      weighed: [(90, 790), (20, 812)],
    ),
    example(
      '9005',
      Sex.female,
      years: 1,
      months: 8,
      weighed: [(60, 305), (12, 338)],
    ),
    example(
      '9006',
      Sex.male,
      years: 1,
      months: 6,
      weighed: [(102, 321), (60, 356.5), (12, 402)],
    ),
    example('9007', Sex.male, months: 9, weighed: [(43, 182), (12, 214)]),
    example('9008', Sex.female, months: 1, weighed: [(12, 46.5)]),
    example(
      '9009',
      Sex.female,
      species: Species.sheep,
      years: 3,
      weighed: [(58, 61)],
    ),
    example(
      '9010',
      Sex.male,
      species: Species.sheep,
      years: 1,
      months: 2,
      approx: true,
    ),
  ];
}
