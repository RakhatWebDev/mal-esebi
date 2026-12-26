import '../../domain/completion.dart';
import '../../domain/find.dart';
import '../../domain/inzh.dart';
import '../../domain/models/models.dart';
import '../repositories/animal_repository.dart';
import 'herd_list_columns.dart';
import 'herd_list_file.dart';
import 'herd_list_values.dart';

/// Why a row is not loaded.
enum RowError {
  noNumber,
  noSex,
  noSpecies,
  badDate,
  badInzh,

  /// The same animal or the same tag is in a row above.
  repeated,

  /// Another animal of the herd has the tag.
  tagTaken,
  other,
}

/// What loading a list would do.
class HerdListPlan {
  const HerdListPlan({
    required this.added,
    required this.completed,
    required this.same,
    required this.left,
    required this.errors,
    required this.examples,
  });

  final List<AnimalDraft> added;

  /// What the list has about animals whose cards lack it, by their ids.
  final Map<String, AnimalDraft> completed;

  /// How many animals have nothing to add to their cards.
  final int same;

  /// How many animals had left the herd before.
  final int left;

  /// In the order of the rows, which have the same numbers as in Excel.
  final List<({int row, RowError error})> errors;

  /// The ids of the examples whose tags the new animals have.
  final List<String> examples;
}

/// Whether the species has to be chosen for the whole list, because neither a
/// column nor the numbers in the state register tell it.
bool needsSpecies(ListColumns columns) =>
    !columns.fields.containsKey(ListField.species) &&
    _rowsOf(columns).any((row) => row.hasNumber && row.inzh == null);

/// Compares a list with the [herd] and with the animals that [left] it.
///
/// The [species] is for the animals whose own is not known from the list, see
/// [needsSpecies].
HerdListPlan planHerdList(
  ListColumns columns, {
  required List<HerdEntry> herd,
  required List<HerdEntry> left,
  required Species? species,
  required CalendarDate today,
}) {
  final rows = _rowsOf(columns).toList();
  final isMonthFirst = areMonthFirst(rows.expand((row) => row.dates));
  for (final row in rows) {
    row.read(chosen: species, today: today, isMonthFirst: isMonthFirst);
  }
  _refuseRepeated(rows);

  final real = [...herd.where((animal) => !animal.isExample)];
  _findCards(
    rows,
    herd: _Cards(real, isLeft: false),
    left: _Cards(left, isLeft: true),
  );

  final parents = _ParentTags(rows, herd: real, left: left);
  final added = <AnimalDraft>[];
  final completed = <String, AnimalDraft>{};
  var same = 0;
  var gone = 0;
  for (final row in rows) {
    if (row.error != null) continue;
    if (row.isGone) {
      gone++;
      continue;
    }
    final draft = row.draft(parents);
    switch (row.card) {
      case null:
        added.add(draft);
      case final card when canComplete(card, draft):
        completed[card.id] = draft;
      default:
        same++;
    }
  }
  final newTags = {for (final animal in added) _key(animal.tag)};
  return HerdListPlan(
    added: added,
    completed: completed,
    same: same,
    left: gone,
    errors: [
      for (final row in rows)
        if (row.error case final error?) (row: row.number, error: error),
    ],
    examples: [
      for (final animal in herd)
        if (animal.isExample && newTags.contains(_key(animal.tag))) animal.id,
    ],
  );
}

/// The rows about animals. A table often goes on with empty ones, where only
/// the species is filled in.
Iterable<_Row> _rowsOf(ListColumns columns) => columns.animals
    .map((row) => _Row(row, columns))
    .where((row) => row.isAnimal);

/// A row of the list and what was found out about its animal.
class _Row {
  _Row(ListRow row, ListColumns columns)
    : number = row.number,
      _hasSpecies = columns.fields.containsKey(ListField.species),
      _isBirthApprox = columns.isBirthApprox,
      _cells = {
        for (final MapEntry(key: field, value: column)
            in columns.fields.entries)
          if (_isFilled(row.cells[column])) field: row.cells[column]!,
      },
      hasLeft = columns.left.any((column) => _isFilled(row.cells[column])) {
    final tag = numberOf(_cells[ListField.tag]);
    final inTag = tag == null ? null : inzhOf(tag);
    final register = numberOf(_cells[ListField.inzh]);
    final inRegister = register == null ? null : inzhOf(register);
    inzh = inRegister ?? inTag;
    hasNumber = tag != null || register != null;
    _isWrongInzh =
        register != null && inRegister == null ||
        inTag != null && inTag != inzh;
    this.tag = switch (inzh) {
      // The serial number is what is printed on the tag.
      final inzh? when tag == null || inTag != null => inzhParts(inzh)!.serial,
      _ => tag ?? '',
    };
  }

  /// As in Excel.
  final int number;
  final bool _hasSpecies;
  final bool _isBirthApprox;

  /// What is written, without the cells that say that there is nothing.
  final Map<ListField, Object> _cells;

  /// Whether the file says so.
  final bool hasLeft;

  static bool _isFilled(Object? cell) =>
      numberOf(cell) != null || isTicked(cell);

  late final String tag;
  late final String? inzh;
  late final bool hasNumber;
  late final bool _isWrongInzh;

  Species? species;
  Sex? sex;
  ListDate? birth;
  CalendarDate? registered;
  CalendarDate? purchase;
  RowError? error;

  /// The animal on this phone, also when it left the herd.
  HerdEntry? card;

  bool get isAnimal =>
      hasLeft ||
      _cells.keys.any(
        (field) => field != ListField.species && field != ListField.birthApprox,
      );

  Iterable<Object> get dates => [
    ?_cells[ListField.birthDate],
    ?_cells[ListField.registered],
    ?_cells[ListField.purchase],
  ];

  bool get isGone => hasLeft || card?.leftDate != null;

  /// The mother in the number of a calf that has no tag yet, as the app itself
  /// numbers them.
  String? get motherInTag {
    if (inzh != null || !_cells.containsKey(ListField.mother)) return null;
    return _temporary.firstMatch(tag)?[1];
  }

  void read({
    required Species? chosen,
    required CalendarDate today,
    required bool isMonthFirst,
  }) {
    final fromInzh = inzh == null ? null : inzhParts(inzh!)!.species;
    final written = _cells[ListField.species];
    species = isOtherSpecies(written)
        ? null
        : speciesOf(written) ?? fromInzh ?? (_hasSpecies ? null : chosen);
    sex = sexOf(_cells[ListField.sex]);
    var isBadDate = false;
    ListDate? date(ListField field, {bool exact = false}) {
      final cell = _cells[field];
      if (cell == null) return null;
      final date = dateOf(cell, today, isMonthFirst: isMonthFirst);
      if (date == null || exact && date.approx) isBadDate = true;
      return date;
    }

    birth = date(ListField.birthDate);
    if (birth case (:final day, approx: false, first: _, last: _)
        when _isBirthApprox || isYes(_cells[ListField.birthApprox])) {
      birth = (
        day: day,
        approx: true,
        first: day.addDays(-_halfYear),
        last: day.addDays(_halfYear),
      );
    }
    // The rest does not matter, nor do the mistakes.
    if (hasLeft) return;

    registered = date(ListField.registered, exact: true)?.day;
    purchase = date(ListField.purchase, exact: true)?.day;
    if (birth case (:final day, approx: false, first: _, last: _)
        when [?registered, ?purchase].any((date) => date < day)) {
      isBadDate = true;
    }

    error = switch (this) {
      _ when !hasNumber => RowError.noNumber,
      _ when _isWrongInzh => RowError.badInzh,
      _ when sex == null => RowError.noSex,
      _ when species == null => RowError.noSpecies,
      _ when fromInzh != null && fromInzh != species => RowError.badInzh,
      _ when isBadDate => RowError.badDate,
      _ when tag.length > maxTagLength => RowError.other,
      _ => null,
    };
  }

  String? get mother => numberOf(_cells[ListField.mother]);

  AnimalDraft draft(_ParentTags parents) {
    final mother = this.mother;
    final motherTag = mother == null
        ? null
        : parents.tagOf(mother, Sex.female, species!);
    final sire = numberOf(_cells[ListField.sire]);
    return AnimalDraft(
      tag: tag,
      tagTemp: switch (motherInTag) {
        null => false,
        final inTag => [
          mother!,
          motherTag!,
        ].map(_withoutZeros).contains(_withoutZeros(inTag)),
      },
      species: species!,
      sex: sex!,
      birthDate: birth?.day,
      birthApprox: birth?.approx ?? false,
      motherTag: motherTag,
      sireTag: sire == null ? null : parents.tagOf(sire, Sex.male, species!),
      inzh: inzh,
      registeredDate: registered,
      purchaseDate: purchase,
    );
  }
}

/// The server keeps no longer tags.
const maxTagLength = 40;

final _temporary = RegExp(r'^(.+)/[0-9]+$');

/// How wrong an approximate date can be when it is not a guess about an adult.
const _halfYear = 183;

/// Finds the rows with a number that a row above has.
void _refuseRepeated(List<_Row> rows) {
  final tags = <String>{};
  final numbers = <String>{};
  for (final row in rows) {
    if (row.error != null || row.hasLeft) continue;
    final isRepeated =
        tags.contains(_key(row.tag)) || numbers.contains(row.inzh);
    if (isRepeated) {
      row.error = RowError.repeated;
      continue;
    }
    tags.add(_key(row.tag));
    if (row.inzh case final inzh?) numbers.add(inzh);
  }
}

/// Finds the animals of the rows on this phone, the surest matches first.
void _findCards(List<_Row> rows, {required _Cards herd, required _Cards left}) {
  final found = <String>{};
  void match(
    Iterable<HerdEntry> Function(_Row row) find, {
    bool hasLeft = false,
  }) {
    for (final row in rows) {
      if (row.error != null || row.hasLeft != hasLeft || row.card != null) {
        continue;
      }
      row.card = find(row).where((card) => found.add(card.id)).firstOrNull;
    }
  }

  // What the file says about them is surer than any guess.
  match(left.withInzh, hasLeft: true);
  match(left.withSerial, hasLeft: true);
  for (final birth in _Birth.values) {
    match((row) => left.withTag(row, birth), hasLeft: true);
    match((row) => left.withOtherTag(row, birth), hasLeft: true);
  }

  match(herd.withInzh);
  match(left.withInzh);
  match(herd.withSerial);
  final mothers = _Mothers(rows, herd: herd, left: left);
  // A row with a mistake can not be compared, so the card with its tag is not
  // given to another row.
  final unknown = {
    for (final row in rows)
      if (row.error != null) _key(row.tag),
  };
  bool isKnown(HerdEntry card) => !unknown.contains(_key(card.tag));
  // The tag could be given again after the list was made, so the animal with
  // this birth is looked for before the one with this tag.
  for (final birth in _Birth.values) {
    match((row) => herd.withTag(row, birth));
    // Its twin can have a tag by now, which looks the same as a new tag of its
    // own.
    match(
      (row) => row.motherInTag == null ? const [] : left.withTag(row, birth),
    );
    match((row) => herd.withOtherTag(row, birth).where(isKnown));
    if (birth == _Birth.fits) {
      match((row) => herd.withBirthOf(row, mothers.of(row)).where(isKnown));
    }
    match(left.withSerial);
    match((row) => left.withTag(row, birth));
    match((row) => left.withOtherTag(row, birth));
    if (birth == _Birth.fits) {
      match((row) => left.withBirthOf(row, mothers.of(row)));
    }
  }
  match((row) {
    if (!herd.hasTag(row.tag)) return const [];
    final cards = herd.withTagAlone(row);
    if (cards.isEmpty) row.error = RowError.tagTaken;
    if (cards.any((card) => found.contains(card.id))) {
      row.error = RowError.repeated;
    }
    return cards;
  });
}

/// How the date of birth on a card agrees with the one in a row. The surest
/// goes first.
enum _Birth {
  fits,

  /// One of them is a guess.
  close,

  /// Only one of them is known, or none.
  unknown,
}

/// Cards of animals by their numbers.
class _Cards {
  _Cards(List<HerdEntry> all, {required this.isLeft}) {
    for (final card in all) {
      _add(_tags, _key(card.tag), card);
      if (card.inzh case final inzh?) _add(_inzh, inzh, card);
      for (final tag in {
        _withoutZeros(card.tag),
        ...card.oldTags.map(_withoutZeros),
      }) {
        _add(_otherTags, tag, card);
      }
      if (card.motherTag case final mother?) {
        _add(_calves, _withoutZeros(mother), card);
      }
    }
  }

  static void _add(
    Map<String, List<HerdEntry>> to,
    String number,
    HerdEntry card,
  ) => to.putIfAbsent(number, () => []).add(card);

  /// Whether they are not in the herd any more. Then it does not matter which
  /// of several cards is the right one: none of them comes back.
  final bool isLeft;

  final _inzh = <String, List<HerdEntry>>{};
  final _tags = <String, List<HerdEntry>>{};

  /// By the old tags too. Excel drops the zeros before a number, so here no tag
  /// has them.
  final _otherTags = <String, List<HerdEntry>>{};

  /// By the numbers of their mothers, without the zeros too.
  final _calves = <String, List<HerdEntry>>{};

  bool hasTag(String tag) => _tags.containsKey(_key(tag));

  Iterable<HerdEntry> withInzh(_Row row) {
    final cards = _inzh[row.inzh] ?? const [];
    final withTag = cards.where((card) => _key(card.tag) == _key(row.tag));
    return (withTag.isEmpty ? cards : withTag).take(1);
  }

  /// The one that has only the serial number written down, as its tag.
  Iterable<HerdEntry> withSerial(_Row row) {
    final inzh = row.inzh;
    if (inzh == null) return const [];
    return _sure([
      for (final tag in [..._endsOf(inzh), inzh])
        for (final card in _tags[tag] ?? const <HerdEntry>[])
          if (card.inzh == null && _isSame(card, row)) card,
    ]);
  }

  /// The one with the tag of this [row]. For [birth] see [_isSame].
  Iterable<HerdEntry> withTag(_Row row, _Birth birth) => _sure([
    for (final card in _tags[_key(row.tag)] ?? const <HerdEntry>[])
      if (_isSame(card, row, birth)) card,
  ]);

  Iterable<HerdEntry> withOtherTag(_Row row, _Birth birth) => _sure([
    for (final card
        in _otherTags[_withoutZeros(row.tag)] ?? const <HerdEntry>[])
      if (_isSame(card, row, birth)) card,
  ]);

  /// The one with the tag of this [row], also when it differs in something. A
  /// person could correct that on the card, but not the species and the state
  /// number.
  Iterable<HerdEntry> withTagAlone(_Row row) {
    final cards = [
      for (final card in _tags[_key(row.tag)] ?? const <HerdEntry>[])
        if (card.species == row.species &&
            _canHaveInzh(card, row) &&
            _isAbout(card, row))
          card,
    ];
    return cards.length == 1
        ? cards
        : _sure([...cards.where((card) => card.sex == row.sex)]);
  }

  /// Those that could have the temporary number of this [row] before they got
  /// a tag: the card does not keep it. They have one of the numbers of its
  /// [mother]. Twins do not differ in anything else, so any of them will do.
  Iterable<HerdEntry> withBirthOf(_Row row, Set<String> mother) => [
    for (final number in mother)
      for (final card in _calves[number] ?? const <HerdEntry>[])
        if (!_temporary.hasMatch(card.tag) && _isSame(card, row, _Birth.fits))
          card,
  ];

  /// Finds the animals with this [number] of any kind.
  Iterable<HerdEntry> withNumber(String number) => [
    ...?_otherTags[_withoutZeros(number)],
    ...?_inzh[inzhOf(number)],
  ];

  List<HerdEntry> _sure(List<HerdEntry> cards) =>
      isLeft || cards.length == 1 ? cards : const [];

  /// Whether everything on the [card] is as in the [row]: tags are given again.
  /// The dates of birth have to agree like [birth] or better.
  static bool _isSame(
    HerdEntry card,
    _Row row, [
    _Birth birth = _Birth.unknown,
  ]) {
    if (card.species != row.species ||
        row.sex != null && card.sex != row.sex ||
        !_canHaveInzh(card, row) ||
        !_wasHere(card, row)) {
      return false;
    }
    final agreement = _birthOf(card, row);
    return agreement != null && agreement.index <= birth.index;
  }

  static bool _canHaveInzh(HerdEntry card, _Row row) =>
      card.inzh == null || row.inzh == null || card.inzh == row.inzh;

  /// An animal that left can not be born or bought after that.
  static bool _wasHere(HerdEntry card, _Row row) => switch (card.leftDate) {
    null => true,
    final left => [
      ?row.birth?.first,
      ?row.purchase,
    ].every((date) => date <= left),
  };

  /// Null when the dates are of different animals.
  static _Birth? _birthOf(HerdEntry card, _Row row) {
    final onCard = card.birthDate;
    final inRow = row.birth;
    if (onCard == null || inRow == null) return _Birth.unknown;
    final difference = onCard.daysSince(inRow.day).abs();
    final isApprox = card.birthApprox || inRow.approx;
    return switch (inRow) {
      _ when onCard >= inRow.first && onCard <= inRow.last => _Birth.fits,
      _ when card.birthApprox && !inRow.approx && difference <= _halfYear =>
        _Birth.fits,
      // The next calf of the same mother comes in a year.
      _
          when isApprox &&
              row.motherInTag == null &&
              difference <= _wrongAboutAdult =>
        _Birth.close,
      _ => null,
    };
  }

  /// Whether the dates of birth can be of the same animal, one of them with a
  /// mistake.
  static bool _isAbout(HerdEntry card, _Row row) {
    final onCard = card.birthDate;
    final inRow = row.birth;
    if (onCard == null || inRow == null) return true;
    final isCalf = row.motherInTag != null;
    if (card.birthApprox && !isCalf) return true;
    return onCard.daysSince(inRow.day).abs() <=
        (isCalf ? _halfYear : _wrongAboutAdult);
  }

  /// People are often a year wrong about it.
  static const _wrongAboutAdult = 2 * 365;
}

/// Finds all numbers of the mothers that the rows have: a card can name the
/// same cow by another one.
class _Mothers {
  _Mothers(Iterable<_Row> rows, {required this.herd, required this.left}) {
    for (final row in rows) {
      if (row.card == null && row.inzh == null) continue;
      for (final number in {_withoutZeros(row.tag), ?row.inzh}) {
        _rows.putIfAbsent(number, () => []).add(row);
      }
    }
  }

  final _Cards herd;
  final _Cards left;
  final _rows = <String, List<_Row>>{};

  /// Without zeros at the beginning. Empty when the [calf] does not have the
  /// number of its mother.
  Set<String> of(_Row calf) {
    final inTag = calf.motherInTag;
    if (inTag == null) return const {};
    final written = calf.mother!;
    final rows = _rows[inzhOf(written) ?? _withoutZeros(written)] ?? const [];
    final cards = {
      for (final row in rows) ?row.card,
      ...herd.withNumber(written),
      ...left.withNumber(written),
    };
    final numbers = {
      for (final number in [
        written,
        for (final row in rows) ...[row.tag, ?row.inzh],
        for (final card in cards) ...[card.tag, ...card.oldTags, ?card.inzh],
      ])
        _withoutZeros(number),
    };
    return numbers.contains(_withoutZeros(inTag)) ? numbers : const {};
  }
}

/// Finds the tags of the mothers and the fathers that the rows have.
class _ParentTags {
  _ParentTags(
    Iterable<_Row> rows, {
    required List<HerdEntry> herd,
    required List<HerdEntry> left,
  }) {
    for (final row in rows) {
      if (row.error != null || row.isGone) continue;
      _addOwner(row.card?.tag ?? row.tag, row.sex!, row.inzh);
    }
    for (final card in herd) {
      for (final tag in [card.tag, ...card.oldTags]) {
        _addOwner(tag, card.sex, card.inzh);
      }
    }
    final inList = _inList(rows);
    final here = [for (final card in herd) _onCard(card, card.tag)];
    final gone = [
      for (final card in left)
        _onCard(card, _nameOfGone(card.tag, card.sex, card.inzh)),
    ];
    _places = {
      for (final sex in Sex.values)
        sex: [
          Parents(sex, herd: inList, left: const []),
          Parents(sex, herd: here, left: gone),
        ],
    };
  }

  /// The state numbers of the animals in the herd by the tags that they have or
  /// had. Null is one without a state number.
  final _owners = <(Sex, String), Set<String?>>{};

  /// The rows of the list first: a number there is of an animal there.
  late final Map<Sex, List<Parents>> _places;

  void _addOwner(String tag, Sex sex, String? inzh) =>
      _owners.putIfAbsent((sex, _key(tag)), () => {}).add(inzh);

  /// The tag would mean another animal if it was given again.
  String _nameOfGone(String tag, Sex sex, String? inzh) =>
      inzh != null &&
          (_owners[(sex, _key(tag))]?.any((other) => other != inzh) ?? false)
      ? inzh
      : tag;

  /// The tag of the only animal with this [number], or the [number] itself.
  String tagOf(String number, Sex sex, Species species) {
    final inzh = inzhOf(number);
    for (final parents in _places[sex]!) {
      List<HerdEntry> find(String number) => [
        for (final animal in parents.find(number))
          if (animal.species == species) animal,
      ];
      var found = find(inzh ?? number);
      if (found.isEmpty) {
        found = inzh == null
            ? find(_withoutZeros(number))
            : [
                for (final end in _endsOf(inzh))
                  for (final animal in find(end))
                    if (animal.inzh == null) animal,
              ];
      }
      if (found.length == 1) return found.single.id;
      if (found.isNotEmpty) break;
    }
    return inzh ?? number;
  }

  List<HerdEntry> _inList(Iterable<_Row> rows) => [
    for (final row in rows)
      if (row
          case _Row(hasNumber: true, :final species?, :final sex?, :final error)
          when error != RowError.repeated)
        _parent(
          switch (row) {
            // Not loaded now, and another animal can have this tag.
            _Row(error: _?) => row.inzh ?? row.tag,
            _Row(isGone: true) => _nameOfGone(
              row.card?.tag ?? row.tag,
              sex,
              row.inzh ?? row.card?.inzh,
            ),
            _ => row.card?.tag ?? row.tag,
          },
          tag: row.tag,
          inzh: row.inzh,
          species: species,
          sex: sex,
        ),
  ];

  static HerdEntry _onCard(HerdEntry card, String name) => _parent(
    name,
    tag: card.tag,
    inzh: card.inzh,
    oldTags: card.oldTags,
    species: card.species,
    sex: card.sex,
  );

  /// The [name] is what is written on the card of a calf. The other numbers by
  /// which people mean the same animal become its old tags.
  static HerdEntry _parent(
    String name, {
    required String tag,
    required String? inzh,
    List<String> oldTags = const [],
    required Species species,
    required Sex sex,
  }) => HerdEntry(
    id: name,
    tag: tag,
    inzh: inzh,
    oldTags: [
      ...oldTags,
      _withoutZeros(tag),
      if (inzh != null) ..._endsOf(inzh),
    ],
    species: species,
    sex: sex,
  );
}

/// What people write down of a number in the state register: the serial number,
/// alone or after the digit of the species.
List<String> _endsOf(String inzh) => [
  inzhParts(inzh)!.serial,
  inzh.substring(3),
];

String _key(String tag) => withoutSpaces(tag).toUpperCase();

String _withoutZeros(String tag) => _key(tag).replaceFirst(_zeros, '');

final _zeros = RegExp(r'^0+(?=[0-9])');
