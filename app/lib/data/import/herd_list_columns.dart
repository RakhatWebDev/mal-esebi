import '../../domain/models/models.dart';
import 'herd_list_file.dart';
import 'herd_list_values.dart';
import 'herd_list_words.dart';

/// What a column of a list can have.
enum ListField {
  tag,
  inzh,
  species,
  sex,
  birthDate,

  /// Whether the date of birth is approximate.
  birthApprox,
  mother,
  sire,
  registered,
  purchase,

  /// That the animal left the herd, e.g. the day: such rows are not loaded.
  left,
}

/// A table whose columns are recognized.
class ListColumns {
  const ListColumns({
    required this.names,
    required this.fields,
    this.left = const {},
    required this.animals,
  });

  /// The names of the columns in the file. Empty when it has none.
  final Map<int, String> names;

  /// The columns of all fields but [ListField.left].
  final Map<ListField, int> fields;

  /// The columns with [ListField.left]. There can be several of them, such as
  /// «Продан», «Пал» and «Забой».
  final Set<int> left;

  /// The rows under the names.
  final List<ListRow> animals;

  /// The columns with something in them, from left to right.
  List<int> get columns =>
      {...names.keys, for (final row in animals) ...row.cells.keys}.toList()
        ..sort();

  /// What is in the columns that will be loaded.
  Map<int, ListField> get found => {
    for (final MapEntry(key: field, value: column) in fields.entries)
      column: field,
    for (final column in left) column: ListField.left,
  };

  /// Whether the name of the column says that its dates of birth are
  /// approximate.
  bool get isBirthApprox =>
      _isApproximate(names[fields[ListField.birthDate]] ?? '');

  /// The same table with [field] in this [column], or with nothing to load
  /// from it when it is null.
  ListColumns withField(int column, ListField? field) => ListColumns(
    names: names,
    fields: {
      for (final MapEntry(key: other, value: place) in fields.entries)
        if (other != field && place != column) other: place,
      if (field != null && field != ListField.left) field: column,
    },
    left: {
      ...left.where((other) => other != column),
      if (field == ListField.left) column,
    },
    animals: animals,
  );

  /// The same table with the columns of [other].
  ListColumns withColumnsOf(ListColumns other) => ListColumns(
    names: names,
    fields: other.fields,
    left: other.left,
    animals: animals,
  );
}

/// Finds the row with the names of the columns, and what is in each of them.
ListColumns findColumns(List<ListRow> rows) {
  final header = _headerIn(rows);
  final names = _Names(header == null ? const {} : rows[header].cells);
  var animals = header == null ? rows : rows.sublist(header + 1);
  if (animals.isNotEmpty && _isNumbering(animals.first)) {
    animals = animals.sublist(1);
  }
  final fields = names.fields();
  _checkNumbers(fields, names, animals);
  return ListColumns(
    names: names.all,
    fields: fields,
    left: names.left,
    animals: animals,
  );
}

/// The index of the row with the names, which can be under a title.
int? _headerIn(List<ListRow> rows) {
  final top = rows.take(30).toList();
  int? best;
  var known = 0;
  var isUnderAnimal = false;
  for (final (index, row) in top.indexed) {
    final names = _Names(row.cells);
    final count = names.known;
    final isAnimal = _isAnimal(row, names);
    if (count > known &&
        !isAnimal &&
        (!isUnderAnimal || count > 1 && !row.cells.values.any(_isValue))) {
      best = index;
      known = count;
    }
    isUnderAnimal |=
        isAnimal &&
        row.cells.values.any(_isValue) &&
        row.cells.values.any((cell) => sexOf(cell) != null);
  }
  if (best != null) return best;

  // The widest of the rows before the first animal.
  var width = 0;
  for (final (index, row) in top.indexed) {
    if (_isAnimal(row, null)) break;
    if (row.cells.length > width) {
      best = index;
      width = row.cells.length;
    }
  }
  return best;
}

/// Whether [row] is about an animal, not a row of [names].
bool _isAnimal(ListRow row, _Names? names) => row.cells.values.any(
  (cell) =>
      cell is String && inzhOf(cell) != null ||
      // «Бык» is also the name of a column, and so is the day of a weighing.
      !(names?.areSure ?? false) &&
          (_isDate(cell) || sexOf(cell) != null || speciesOf(cell) != null),
);

bool _isDate(Object cell) =>
    cell is CalendarDate || cell is String && _date.hasMatch(cell);

/// Whether a [cell] is a number or a date.
bool _isValue(Object cell) =>
    cell is num ||
    _isDate(cell) ||
    cell is String && (_digits.hasMatch(cell) || inzhOf(cell) != null);

final _date = RegExp(r'^\d{1,4}[./-]\d{1,2}[./-]\d{1,4}$');
final _digits = RegExp(r'^\d+$');

/// Official tables have the numbers of the columns under their names.
bool _isNumbering(ListRow row) {
  final numbers = [for (final cell in row.cells.values) int.tryParse('$cell')];
  if (numbers.length < 3) return false;
  for (final (index, number) in numbers.indexed) {
    if (number != index + 1) return false;
  }
  return true;
}

/// What the names of the columns say together.
class _Names {
  _Names(Map<int, Object> cells)
    : all = cells.map((column, cell) => MapEntry(column, textOf(cell))) {
    for (final MapEntry(key: column, value: name) in all.entries) {
      _words[column] = wordsOf(name);
      if (fieldOf(name) case final field?) _fields[column] = field;
    }
    if (_isJournal) {
      // Here «Корова» and «Телёнок» have their numbers.
      for (final column in all.keys) {
        if (_isOnly(column, _calf) || _isOnly(column, _cow)) {
          _fields[column] = ListField.tag;
        }
      }
    }
  }

  final Map<int, String> all;
  final _words = <int, List<String>>{};
  final _fields = <int, ListField>{};

  bool _has(int column, RegExp word) => _words[column]!.any(word.hasMatch);

  bool _isOnly(int column, RegExp word) =>
      _words[column]!.isNotEmpty && _words[column]!.every(word.hasMatch);

  bool _isAboutCalf(int column) => _has(column, _calf);

  bool _isAboutCow(int column) => _has(column, _cow) && !_isAboutCalf(column);

  static bool _isNumber(ListField? field) =>
      field == ListField.tag || field == ListField.inzh;

  bool _hasField(ListField field, {required bool aboutCalf}) =>
      _fields.entries.any(
        (entry) => entry.value == field && _isAboutCalf(entry.key) == aboutCalf,
      );

  /// Whether every row is about a calf, and the cow is its mother.
  late final bool _isJournal = _findJournal();

  bool _findJournal() {
    bool isBoth(ListField field) =>
        _hasField(field, aboutCalf: true) && _hasField(field, aboutCalf: false);
    final hasSexOfCalf = _hasField(ListField.sex, aboutCalf: true);
    // The list is about cows and also tells about their last calves.
    if (isBoth(ListField.sex) || isBoth(ListField.birthDate) && !hasSexOfCalf) {
      return false;
    }
    if (hasSexOfCalf || _hasField(ListField.birthDate, aboutCalf: true)) {
      return true;
    }
    return all.keys.any(
          (column) => _isNumber(_fields[column]) && _isAboutCow(column),
        ) &&
        all.keys.any(
          (column) =>
              _isNumber(_fields[column]) && _isAboutCalf(column) ||
              _isOnly(column, _calf),
        );
  }

  /// Whether the animals have numbers of which no name says that it is of a
  /// cow or a calf.
  late final bool _hasPlainTag = _fields.entries.any(
    (entry) =>
        entry.value == ListField.tag &&
        !_isAboutCalf(entry.key) &&
        !_isAboutCow(entry.key) &&
        _isExactTag(entry.key),
  );

  bool _isExactTag(int column) =>
      !_isVague(all[column]!) && !_has(column, _code);

  /// The nearest column to the left, or this one, whose name says whose number
  /// is there. One name can stand over several columns.
  int? _ownerOf(int column) {
    for (var place = column; place >= 0; place--) {
      final field = _fields[place];
      if (field == ListField.mother ||
          field == ListField.sire ||
          _words.containsKey(place) &&
              (_isAboutCalf(place) || _isAboutCow(place))) {
        return place;
      }
      // Another name of its own begins another group.
      if (!_isJournal && _words.containsKey(place)) return null;
    }
    return null;
  }

  /// Whether a number in this [column] can be of the animal of the row.
  bool isOwnNumber(int column) {
    final owner = _ownerOf(column);
    if (owner == null) return !_isJournal;
    if (const {ListField.mother, ListField.sire}.contains(_fields[owner])) {
      return false;
    }
    final isOfCalf = _isAboutCalf(owner);
    if (_isJournal) return isOfCalf;
    // A list of calves begins with their numbers, and in a list of cows they
    // are the last.
    return !_hasPlainTag &&
        (!isOfCalf ||
            !_fields.entries.any(
              (entry) =>
                  entry.value == ListField.inzh &&
                  !_isAboutCalf(entry.key) &&
                  entry.key < column,
            ));
  }

  /// What this [column] has. Null when it is about another animal.
  ListField? _fieldIn(int column) {
    final field = _fields[column];
    if (_isJournal) {
      if (_isCalving(column)) return ListField.birthDate;
      if (_isAboutCow(column)) {
        final isMother = _isNumber(field) || field == ListField.mother;
        return isMother ? ListField.mother : null;
      }
      return switch (field) {
        // It is not known whose tag it is.
        ListField.tag when !_isAboutCalf(column) => null,
        ListField.inzh when !isOwnNumber(column) => null,
        _ => field,
      };
    }
    if (_isNumber(field)) return isOwnNumber(column) ? field : null;
    return _isAboutCalf(column) ? null : field;
  }

  /// The day of birth of the calf in a journal.
  bool _isCalving(int column) =>
      _has(column, _calving) &&
      _words[column]!.every(
        (word) =>
            _calving.hasMatch(word) ||
            _day.hasMatch(word) ||
            _cow.hasMatch(word),
      );

  /// How exactly the name says that the [column] has this [field].
  int _exactness(ListField field, int column) => switch (field) {
    ListField.tag when _isVague(all[column]!) => 0,
    ListField.tag when _has(column, _code) => 1,
    // People have an individual number too.
    ListField.inzh => _isNamedInzh(all[column]!) ? 1 : 0,
    ListField.birthDate =>
      (_isAboutCalf(column)
              ? 4
              : _isCalving(column)
              ? 2
              : 0) +
          (_isApproximate(all[column]!) ? 0 : 1),
    ListField.mother || ListField.sire => _has(column, _petName) ? 0 : 1,
    ListField.purchase => _has(column, _day) ? 1 : 0,
    _ => 2,
  };

  /// The columns of the fields but [ListField.left]. The first one with a field
  /// gets it, unless another name is more exact. Does not look at the columns
  /// [except] these.
  Map<ListField, int> fields({Set<int> except = const {}}) {
    final fields = <ListField, int>{};
    for (final column in all.keys) {
      if (except.contains(column)) continue;
      final field = _fieldIn(column);
      if (field == null || field == ListField.left) continue;
      final other = fields[field];
      if (other == null ||
          _exactness(field, column) > _exactness(field, other)) {
        fields[field] = column;
      }
    }
    for (final MapEntry(key: column, value: name) in all.entries) {
      // «Дата рождения примерная» beside the date itself.
      if (_isApproximate(name) &&
          !_isAboutCow(column) &&
          !fields.containsValue(column)) {
        fields.putIfAbsent(ListField.birthApprox, () => column);
      }
    }
    return fields;
  }

  Set<int> get left => {
    for (final column in all.keys)
      if (_fieldIn(column) == ListField.left) column,
  };

  /// The other columns with this [field], from left to right.
  Iterable<int> othersWith(ListField field, {required int than}) =>
      all.keys.where((column) => column != than && _fieldIn(column) == field);

  late final int known = fields().length + (left.isEmpty ? 0 : 1);

  /// Whether they can not be about one animal: a note about it can also have a
  /// word such as «куплен».
  late final bool areSure =
      known > 1 &&
      const {
        ListField.tag,
        ListField.inzh,
        ListField.sex,
        ListField.birthDate,
      }.any(fields().containsKey);
}

bool _isApproximate(String name) => wordsOf(name).any(_approximate.hasMatch);

bool _isNamedInzh(String name) => wordsOf(name).any(_inzh.hasMatch);

/// Looks at the numbers themselves: «Номер животного» can be a number in the
/// state register, and in the column «ИНЖ» there can be ordinary tags.
void _checkNumbers(
  Map<ListField, int> fields,
  _Names names,
  List<ListRow> animals,
) {
  List<String> numbersIn(int column) => [
    for (final row in animals) ?numberOf(row.cells[column]),
  ];
  bool isRegister(int column) {
    final numbers = numbersIn(column);
    final known = numbers.where((number) => inzhOf(number) != null).length;
    return known > 0 && known * 2 >= numbers.length;
  }

  // «Номер» is often the number of the row.
  bool isCounter(int? column) =>
      column != null &&
      _isVague(names.all[column] ?? '') &&
      numbersIn(column).indexed
          .every((number) => int.tryParse(number.$2) == number.$1 + 1);

  // A name of a mother finds nobody, and her number is beside it.
  for (final field in [ListField.mother, ListField.sire]) {
    bool hasNumbers(int column) => numbersIn(column).any(_digit.hasMatch);
    final parent = fields[field];
    if (parent == null || hasNumbers(parent)) continue;
    final other = names
        .othersWith(field, than: parent)
        .where(hasNumbers)
        .firstOrNull;
    if (other != null) fields[field] = other;
  }

  final inzh = fields[ListField.inzh];
  if (inzh != null && isRegister(inzh)) {
    if (isCounter(fields[ListField.tag])) fields.remove(ListField.tag);
    return;
  }

  final tag = fields[ListField.tag];
  final columns = {for (final row in animals.take(50)) ...row.cells.keys};
  final found = (columns.toList()..sort())
      .where(
        (column) =>
            column == tag ||
            !fields.containsValue(column) &&
                _canBeNumber(names.all[column]) &&
                names.isOwnNumber(column),
      )
      .where(isRegister)
      .firstOrNull;
  if (found != null) {
    if (found == tag) {
      fields.remove(ListField.tag);
      final other = names.fields(except: {found})[ListField.tag];
      if (other != null && !isCounter(other)) fields[ListField.tag] = other;
    }
    fields[ListField.inzh] = found;
  }
  if (inzh == null || numbersIn(inzh).isEmpty) return;
  if (!fields.containsKey(ListField.tag) || isCounter(tag)) {
    if (found == null) fields.remove(ListField.inzh);
    fields[ListField.tag] = inzh;
  } else if (found == null &&
      !_isNamedInzh(names.all[inzh] ?? '') &&
      numbersIn(inzh).every((number) => inzhOf(number) == null)) {
    fields.remove(ListField.inzh);
  }
}

final _digit = RegExp('[0-9]');

/// Whether a column with this [name] can have a number of an animal.
bool _canBeNumber(String? name) {
  if (name == null) return true;
  final words = wordsOf(name);
  return words.any(_number.hasMatch) && !words.any(_somethingElse.hasMatch);
}

/// What a column with this name has. Null when it is not needed.
ListField? fieldOf(String name) {
  final words = wordsOf(name);
  bool has(RegExp word) => words.any(word.hasMatch);

  if (words.isEmpty || has(_somethingElse)) return null;
  if (has(_leaving)) {
    return has(_reason) || has(_tag) || _forSale.hasMatch(words.join(' '))
        ? null
        : ListField.left;
  }
  if (has(_approximate) && !has(_birth)) return ListField.birthApprox;
  if (has(_mother)) return has(_aboutParent) ? null : ListField.mother;
  if (has(_sire)) return has(_aboutParent) ? null : ListField.sire;
  if (has(_buying)) return ListField.purchase;
  if (has(_birth) || const {'д р', 'др'}.contains(words.join(' '))) {
    return has(_number) ? null : ListField.birthDate;
  }
  if (has(_day)) return has(_registration) ? ListField.registered : null;
  if (has(_kind)) {
    return words.every(
          (word) =>
              _kind.hasMatch(word) ||
              _animal.hasMatch(word) ||
              _farmed.hasMatch(word),
        )
        ? ListField.species
        : null;
  }
  if (has(_register)) return ListField.inzh;
  if (has(_sex)) return ListField.sex;
  if (has(_tag) ||
      has(_number) && (has(_animal) || has(_calf)) ||
      _isVague(name)) {
    return ListField.tag;
  }
  return null;
}

bool _isVague(String name) => const {
  'номер',
  'нөмір',
  'нөмірі',
  'номир',
  'номири',
  'н?мір',
  'н?мірі',
}.contains(wordsOf(name).join(' '));

final _somethingElse = anyWord(
  r'возраст жасы порода породы тұқым вес$ весы масса салма взвеш өлше '
  'привив вакцин екпе обработ исслед болезн владел хозя иесі '
  r'паспорт құжат мест жері$ цен стоим баға старая старый прежн ескі '
  r'цвет түсі$ количес саны$ иин$ жсн$ бин$ тип$ нет$ без$ жоқ$ '
  // What is only planned, and the bull that a cow is mated with.
  'план ожида предполаг жоспар күтіл осемен случк случен покры ұрықтан '
  'стельн суягн буаз закреп отар '
  'сатылатын сатылымға сатуға сойылатын союға шығарылатын',
);
final _leaving = anyWord(
  'выбыт выбыл убыти убыл снят списан продан продаж реализ падеж погиб гибел '
  r'пал$ пала$ пало$ забой забоя забит убой$ убоя$ убит выбрак потеря '
  r'шығарыл шығару$ сатыл сату$ сойыл сою$ өлген өлім жоғал',
);
final _reason = anyWord('причин себе');
// «На продажу» says that it is still here.
final _forSale = RegExp(
  '(?:^| )(?:на|к|для) (?:продаж|забо|убо|списан|реализ|выбрак)',
);
final _approximate = anyWord('пример приблиз шамамен');
final _mother = anyWord(r'матер мать матк енес анас ана$');
final _sire = anyWord('отец отц бык производит аталы әке бұқа');
final _aboutParent = anyWord(r'дат рожд вид$ туған');
final _buying = anyWord('покуп куплен приобр сатып');
final _birth = anyWord('рожд родил туған туыл');
final _day = anyWord('дат күн');
final _registration = anyWord(
  'регистр учет присво бирков тіркел тіркеу сырғала',
);
final _inzh = anyWord('инж');
final _register = anyWord('инж индивид идентиф жеке');
final _sex = anyWord(r'пол$ половозр жыныс sex$');
final _kind = anyWord(r'вид$ түр$ түрі$');
final _cow = anyWord(r'коров овц овец сиыр қой$ қойдың$ саулық');
final _calf = anyWord(
  'телен телят ягнен ягнят приплод бұзау [қ?]озы '
  r'төл$ төлі$ төлдің$ төлінің$',
);
final _calving = anyWord('отел окот төлде бұзаула қозда');
final _animal = anyWord(
  r'животн скот мал$ малдың$ жануар коров сиыр овц овец қой$ қойдың$ саулық '
  'голов',
);
// In «с/х животных» and «Вид (КРС/МРС)».
final _farmed = anyWord(r'с$ х$ крс$ мрс$ іқм$');
final _petName = anyWord(r'кличк имя$ аты$ лақап');
final _tag = anyWord(r'бирк сырға инв$ инвентар');
final _code = anyWord('код штрих');
final _number = anyWord('# номер нөмір код штрих');
