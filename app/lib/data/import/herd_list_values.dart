import '../../domain/age.dart';
import '../../domain/inzh.dart';
import '../../domain/models/models.dart';
import 'herd_list_words.dart';

// What people and programs write in the cells of a list. A cell is as in
// `ListRow`, null when it is empty.

/// The number or the name of an animal. Null when the cell only says that
/// there is none.
String? numberOf(Object? cell) {
  final written = textOf(cell);
  if (_formulaError.hasMatch(written)) return null;
  final text = written.replaceFirst(_numberSign, '');
  final words = wordsOf(text);
  final isNothing =
      words.every((word) => word == '?') ||
      _nothing.hasMatch(words.first) ||
      const {'н д', 'б н', 'б б'}.contains(words.join(' ')) ||
      _onlyZeros.hasMatch(text);
  return isNothing ? null : text;
}

/// A cell as a person sees it in Excel.
String textOf(Object? cell) => switch (cell) {
  null => '',
  CalendarDate(:final year, :final month, :final day) =>
    '${'$day'.padLeft(2, '0')}.${'$month'.padLeft(2, '0')}.$year',
  // Excel keeps every number as a fraction.
  final double number when number == number.roundToDouble() =>
    number.toStringAsFixed(0),
  _ => '$cell',
};

final _numberSign = RegExp(r'^[№#]\s*');
final _nothing = anyWord(
  r'нет$ нету$ не$ без$ неизв отсутств жоқ$ белгісіз сырғасыз ложь$ false$',
);
// A formula in Excel gives it when there is no value, and programs write a date
// from the beginning of their calendar.
final _onlyZeros = RegExp(
  r'^(?:0+|01\.01\.0001.*|0001-01-01.*|00\.0[01]\.[0-9]{4}|30\.12\.1899)$',
);
final _formulaError = RegExp(r'^#(?:[\p{L}/0]+[!?]|Н/Д|N/A)$', unicode: true);

/// The number in the state register that [text] is, also when it was typed with
/// Russian letters or read from the barcode of a tag. Null when it is not one.
String? inzhOf(String text) {
  final number = text
      .toUpperCase()
      .replaceAll(_separators, '')
      .replaceAllMapped(_russian, (letter) => _latin[letter[0]]!);
  return inzhParts(number) != null ? number : inzhFromBarcode(number);
}

final _separators = RegExp(r'[\s.-]');
const _latin = {
  'А': 'A',
  'В': 'B',
  'Е': 'E',
  'К': 'K',
  'М': 'M',
  'Н': 'H',
  'О': 'O',
  'Р': 'P',
  'С': 'C',
  'Т': 'T',
  'У': 'Y',
  'Х': 'X',
};
final _russian = RegExp('[${_latin.keys.join()}]');

/// Null when the cell does not tell the sex, or tells both.
Sex? sexOf(Object? cell) => _meaning(cell, _sexes);

/// Null when the cell does not tell the species, or it is not one that the app
/// knows.
Species? speciesOf(Object? cell) => _meaning(cell, _species);

T? _meaning<T>(Object? cell, Map<T?, RegExp> meanings) {
  final words = wordsOf(textOf(cell));
  final found = {
    for (final MapEntry(key: meaning, value: word) in meanings.entries)
      if (words.any(word.hasMatch)) meaning,
  };
  return found.length == 1 ? found.single : null;
}

final _sexes = {
  Sex.female: anyWord(
    r'самк ж$ жен коров телк телоч нетел матк овцематк ярк яроч '
    r'ұрғаш сиыр қашар құнажын саулық f$ female',
  ),
  Sex.male: anyWord(
    r'самец самц м$ муж бык быч вол$ баран валух '
    r'еркек бұқа өгіз қошқар m$ male',
  ),
};

final _species = {
  Species.cattle: anyWord(
    r'крс$ крупн коров бык быч тел нетел '
    r'іқм$ ірі$ мүйізд сиыр бұқа бұзау тана$ құнажын өгіз қашар cattle',
  ),
  Species.sheep: anyWord(
    r'мрс$ мелк овц овец баран ягн ярк яроч валух '
    r'қой қошқар [қ?]озы тоқты саулық ұсақ sheep',
  ),
  // The app does not keep these.
  null: anyWord(r'коз ешкі лошад жылқы верблюд түйе'),
};

/// Whether the cell tells a species that the app does not keep.
bool isOtherSpecies(Object? cell) =>
    wordsOf(textOf(cell)).any(_species[null]!.hasMatch);

/// Whether the cell says yes, e.g. in the column «Дата примерная».
bool isYes(Object? cell) =>
    isTicked(cell) || wordsOf(textOf(cell)).any(_yes.hasMatch);

final _yes = anyWord(r'да$ иә$ 1$ v$ yes$ true$ пример шамамен');

/// Whether the cell has only a mark, such as «+», and no words.
bool isTicked(Object? cell) => _tick.hasMatch(textOf(cell));

final _tick = RegExp(r'^[+✓✔√☑✅]\uFE0F?$');

/// A date from a list. When only its month or year was written, [approx] is
/// true, and [first] and [last] are the ends of that time. The [day] is the
/// middle of the part of it that has come.
typedef ListDate = ({
  CalendarDate day,
  bool approx,
  CalendarDate first,
  CalendarDate last,
});

/// A whole date.
ListDate _whole(CalendarDate day) =>
    (day: day, approx: false, first: day, last: day);

/// Whether the dates in [cells] are written like in America, with the month
/// before the day. It is so only when one of them can not be read otherwise.
bool areMonthFirst(Iterable<Object> cells) {
  final dates = [for (final cell in cells) ?_slashDay.firstMatch(textOf(cell))];
  return dates.any((date) => int.parse(date[2]!) > 12) &&
      dates.every((date) => int.parse(date[1]!) <= 12);
}

/// Null when the cell is not a date, or an animal in the herd [today] could not
/// have it. For [isMonthFirst] see [areMonthFirst].
ListDate? dateOf(Object cell, CalendarDate today, {bool isMonthFirst = false}) {
  final date = switch (cell) {
    CalendarDate() => _whole(cell),
    // Of a cell without a format: otherwise it would be a CalendarDate.
    num() when cell > 20000 && cell < 80000 => _whole(
      CalendarDate(1899, 12, 30).addDays(cell.floor()),
    ),
    _ => _readDate(textOf(cell), today, isMonthFirst: isMonthFirst),
  };
  if (date == null) return null;
  final first = CalendarDate(today.year - maxAgeYears, 1, 1);
  return date.day > today || date.day < first ? null : date;
}

ListDate? _readDate(
  String text,
  CalendarDate today, {
  required bool isMonthFirst,
}) {
  if (_day.firstMatch(text) case final match?) {
    final isMonth = isMonthFirst && _slashDay.hasMatch(text);
    final year = int.parse(match[3]!);
    return _exact(
      switch (match[3]!.length) {
        4 => year,
        // Nobody writes a year that has not come yet.
        _ =>
          today.year ~/ 100 * 100 + year - (year > today.year % 100 ? 100 : 0),
      },
      int.parse(match[isMonth ? 1 : 2]!),
      int.parse(match[isMonth ? 2 : 1]!),
    );
  }
  if (_isoDay.firstMatch(text) case final match?) {
    return _exact(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
  }
  if (_month.firstMatch(text) case final match?) {
    final year = int.parse(match[2] ?? match[3]!);
    final month = int.parse(match[1] ?? match[4]!);
    return month < 1 || month > 12
        ? null
        : _middle(
            CalendarDate(year, month, 1),
            month == 12
                ? CalendarDate(year, 12, 31)
                : CalendarDate(year, month + 1, 1).addDays(-1),
            today,
          );
  }
  if (_year.firstMatch(text) case final match?) {
    final year = int.parse(match[1]!);
    return _middle(CalendarDate(year, 1, 1), CalendarDate(year, 12, 31), today);
  }
  return null;
}

ListDate? _exact(int year, int month, int day) {
  try {
    return _whole(CalendarDate(year, month, day));
  } on ArgumentError {
    return null;
  }
}

/// Some day from [first] to [last], but not after [today].
ListDate _middle(CalendarDate first, CalendarDate last, CalendarDate today) {
  final end = today < first || last < today ? last : today;
  return (
    day: first.addDays(end.daysSince(first) ~/ 2),
    approx: true,
    first: first,
    last: last,
  );
}

final _day = RegExp(
  r'^(\d{1,2})[./,-](\d{1,2})[./,-](\d{4}|\d{2})(?:[\sг].*)?$',
);
final _slashDay = RegExp(r'^(\d{1,2})/(\d{1,2})/\d');
final _isoDay = RegExp(r'^(\d{4})[./-](\d{1,2})[./-](\d{1,2})(?:[\sT].*)?$');
final _month = RegExp(r'^(?:(\d{1,2})[./-](\d{4})|(\d{4})[./-](\d{1,2}))$');
final _year = RegExp(r'^(\d{4})(?:\s?[гж].*)?$');
