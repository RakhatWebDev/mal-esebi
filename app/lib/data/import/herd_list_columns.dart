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

  /// The day when the animal left the herd: such rows are not loaded.
  left,
}

/// A table whose columns are recognized.
class ListColumns {
  const ListColumns({
    required this.names,
    required this.fields,
    required this.animals,
  });

  /// The names of the columns in the file. Empty when it has none.
  final Map<int, String> names;
  final Map<ListField, int> fields;

  /// The rows under the names.
  final List<ListRow> animals;

  /// The columns with something in them, from left to right.
  List<int> get columns =>
      {...names.keys, for (final row in animals) ...row.cells.keys}.toList()
        ..sort();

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
      ?field: column,
    },
    animals: animals,
  );
}

/// Finds the row with the names of the columns, and what is in each of them.
ListColumns findColumns(List<ListRow> rows) {
  final header = _header(rows);
  final names = {
    for (final MapEntry(key: column, :value)
        in (header == null ? const <int, Object>{} : rows[header].cells)
            .entries)
      column: textOf(value),
  };
  var animals = header == null ? rows : rows.sublist(header + 1);
  if (animals.isNotEmpty && _isNumbering(animals.first)) {
    animals = animals.sublist(1);
  }
  final fields = _fieldsOf(names);
  _checkNumbers(fields, names, animals);
  return ListColumns(names: names, fields: fields, animals: animals);
}

/// The index of the row with the names, which can be under a title.
int? _header(List<ListRow> rows) {
  final top = rows.take(30).toList();
  int? best;
  var known = 0;
  for (final (index, row) in top.indexed) {
    final count = _fieldsOf(row.cells).length;
    if (count > known && !_isAnimal(row, knownNames: count)) {
      best = index;
      known = count;
    }
  }
  if (best != null) return best;

  // The widest of the rows before the first animal.
  var width = 0;
  for (final (index, row) in top.indexed) {
    if (_isAnimal(row, knownNames: 0)) break;
    if (row.cells.length > width) {
      best = index;
      width = row.cells.length;
    }
  }
  return best;
}

/// Whether [row] is about an animal, not a row of names.
bool _isAnimal(ListRow row, {required int knownNames}) => row.cells.values.any(
  (cell) =>
      cell is String && inzhOf(cell) != null ||
      // «Бык» is also the name of a column, and so is the day of a weighing.
      knownNames < 2 &&
          (cell is CalendarDate ||
              cell is String && _date.hasMatch(cell) ||
              sexOf(cell) != null ||
              speciesOf(cell) != null),
);

final _date = RegExp(r'^\d{1,4}[./-]\d{1,2}[./-]\d{1,4}$');

/// Official tables have the numbers of the columns under their names.
bool _isNumbering(ListRow row) {
  final numbers = [for (final cell in row.cells.values) int.tryParse('$cell')];
  if (numbers.length < 3) return false;
  for (final (index, number) in numbers.indexed) {
    if (number != index + 1) return false;
  }
  return true;
}

/// The first column with a field gets it, unless the name of another one says
/// more exactly that it has it.
Map<ListField, int> _fieldsOf(Map<int, Object> cells) {
  final names = cells.map((column, cell) => MapEntry(column, textOf(cell)));
  final isAboutCalves = names.values.any(
    (name) => fieldOf(name) != null && wordsOf(name).any(_calf.hasMatch),
  );
  final fields = <ListField, int>{};
  for (final MapEntry(key: column, value: name) in names.entries) {
    var field = fieldOf(name);
    if (field == null) continue;
    if (isAboutCalves &&
        (field == ListField.tag || field == ListField.inzh) &&
        wordsOf(name).any(_cow.hasMatch)) {
      field = ListField.mother;
    }
    final other = fields[field];
    if (other == null ||
        !_isExact(field, names[other]!) && _isExact(field, name)) {
      fields[field] = column;
    }
  }
  for (final MapEntry(key: column, value: name) in names.entries) {
    // «Дата рождения примерная» beside the date itself.
    if (_isApproximate(name) && !fields.containsValue(column)) {
      fields.putIfAbsent(ListField.birthApprox, () => column);
    }
  }
  return fields;
}

bool _isExact(ListField field, String name) => switch (field) {
  // «Номер» can be anything.
  ListField.tag => !_isVague(name),
  // People have an individual number too.
  ListField.inzh => _isNamedInzh(name),
  ListField.birthDate => !_isApproximate(name),
  _ => true,
};

bool _isApproximate(String name) => wordsOf(name).any(_approximate.hasMatch);

bool _isNamedInzh(String name) => wordsOf(name).any(_inzh.hasMatch);

/// Looks at the numbers themselves: «Номер животного» can be a number in the
/// state register, and in the column «ИНЖ» there can be ordinary tags.
void _checkNumbers(
  Map<ListField, int> fields,
  Map<int, String> names,
  List<ListRow> animals,
) {
  Iterable<String> numbersIn(int column) =>
      animals.map((row) => numberOf(row.cells[column])).nonNulls;
  bool isRegister(int column) {
    final numbers = numbersIn(column);
    final known = numbers.where((number) => inzhOf(number) != null).length;
    return known > 0 && known * 2 >= numbers.length;
  }

  final inzh = fields[ListField.inzh];
  if (inzh != null && isRegister(inzh)) return;

  final tag = fields[ListField.tag];
  final columns = {for (final row in animals.take(50)) ...row.cells.keys};
  final found = (columns.toList()..sort())
      .where(
        (column) =>
            column == tag ||
            !fields.containsValue(column) && _canBeNumber(names[column]),
      )
      .where(isRegister)
      .firstOrNull;
  if (found != null) {
    if (found == tag) fields.remove(ListField.tag);
    fields[ListField.inzh] = found;
  }
  if (inzh == null || numbersIn(inzh).isEmpty) return;
  if (!fields.containsKey(ListField.tag)) {
    if (found == null) fields.remove(ListField.inzh);
    fields[ListField.tag] = inzh;
  } else if (found == null &&
      !_isNamedInzh(names[inzh] ?? '') &&
      numbersIn(inzh).every((number) => inzhOf(number) == null)) {
    fields.remove(ListField.inzh);
  }
}

/// Whether a column with this [name] can have the number of the animal itself.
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
    return ListField.birthDate;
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
  r'цвет түсі$ количес саны$ иин$ жсн$ бин$ '
  // What is only planned, and the bull that a cow is mated with.
  'план ожида предполаг жоспар күтіл осемен случк случен покры ұрықтан',
);
final _leaving = anyWord(
  'выбыт выбыл убыти убыл снят списан продан продаж падеж '
  r'пал$ пала$ пало$ забой забоя забит потеря '
  'шығарыл сатыл сойыл өлген өлім жоғал',
);
final _reason = anyWord('причин себе');
final _forSale = RegExp('(?:^| )(?:на|к|для) продаж');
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
final _cow = anyWord('коров сиыр');
final _calf = anyWord('теленк телят ягненк ягнят приплод бұзау [қ?]озы');
final _animal = anyWord(
  r'животн скот мал$ малдың$ жануар коров сиыр овц овец голов',
);
// In «с/х животных».
final _farmed = anyWord(r'с$ х$');
final _tag = anyWord(r'бирк сырға инв$ инвентар');
final _number = anyWord('# номер нөмір код штрих');
