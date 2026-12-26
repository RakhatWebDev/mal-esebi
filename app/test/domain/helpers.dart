import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/age.dart';
import 'package:app/domain/models/models.dart';
import 'package:intl/intl.dart';

const settings = FarmSettings();

CalendarDate day(String iso) => CalendarDate.fromJson(iso);

final today = day('2026-12-25');

/// The words of the prototype. In the app they come from the ARB files.
final ru = AgeWords(
  years: (n) =>
      '$n ${Intl.plural(n, locale: 'ru', one: 'год', few: 'года', many: 'лет', other: 'года')}',
  months: (n) => '$n мес',
  lessThanMonth: 'меньше месяца',
  approx: (age) => 'около $age',
  unknown: 'не указан',
);

final kk = AgeWords(
  years: (n) => '$n жас',
  months: (n) => '$n ай',
  lessThanMonth: 'бір айға жетпеген',
  approx: (age) => 'шамамен $age',
  unknown: 'көрсетілмеген',
);

/// A cow without a date of birth unless told otherwise.
HerdEntry entry(
  String tag, {
  Species species = Species.cattle,
  Sex sex = Sex.female,
  String? born,
  bool approx = false,
  bool example = false,
  bool conflict = false,
  String? weighed = '2026-12-25',
  bool noTag = false,
  List<String> oldTags = const [],
  String? inzh,
  String? due,
  String? bought,
  String? left,
  LeftReason reason = LeftReason.sold,
}) => HerdEntry(
  id: tag,
  tag: tag,
  tagTemp: noTag,
  oldTags: oldTags,
  inzh: inzh,
  dueDate: due == null ? null : day(due),
  purchaseDate: bought == null ? null : day(bought),
  leftDate: left == null ? null : day(left),
  leftReason: left == null ? null : reason,
  species: species,
  sex: sex,
  birthDate: born == null ? null : day(born),
  birthApprox: approx,
  isExample: example,
  tagConflict: conflict,
  lastWeighing: weighed == null ? null : weighing(weighed, 400),
);

/// So many animals of every group.
List<HerdEntry> herdOf(Map<AnimalGroup, int> heads) => [
  for (final MapEntry(key: group, value: count) in heads.entries)
    for (var i = 0; i < count; i++)
      switch (group) {
        AnimalGroup.cow => entry('cow $i'),
        AnimalGroup.bull => entry('bull $i', sex: Sex.male),
        AnimalGroup.heifer => entry('heifer $i', born: '2025-06-01'),
        AnimalGroup.steer => entry(
          'steer $i',
          sex: Sex.male,
          born: '2025-06-01',
        ),
        AnimalGroup.calf => entry('calf $i', born: '2026-06-01'),
        AnimalGroup.sheep => entry('sheep $i', species: Species.sheep),
      },
];

Weighing weighing(
  String date,
  double kg, {
  int enteredAt = 0,
  bool deleted = false,
}) => Weighing(
  id: '$date-$enteredAt',
  farmId: 'farm',
  animalId: 'animal',
  date: day(date),
  kg: kg,
  source: WeighingSource.scale,
  createdAt: DateTime.utc(2026, 12, 25, enteredAt),
  deletedAt: deleted ? DateTime.utc(2026, 12, 25) : null,
);
