import '../data/repositories/animal_repository.dart';
import 'inzh.dart';
import 'models/models.dart';

/// The animals that a typed or scanned number can mean, usually one.
///
/// Looks for a tag, then for a number in the state register, then for an old
/// tag, and only then for the last digits of the first two, at least four of
/// them. Stops as soon as something is found.
List<HerdEntry> findByNumber(Iterable<HerdEntry> herd, String text) {
  final whole = _Numbers(herd).find(text);
  return whole.isNotEmpty ? whole : _byLastDigits(herd, _key(text));
}

List<HerdEntry> _byLastDigits(Iterable<HerdEntry> herd, String number) {
  // The tag of an animal can be all that was written down of its number in the
  // state register.
  if (inzhParts(number) case (:final species, :final serial)) {
    return [
      for (final animal in herd)
        if (animal.inzh == null &&
            animal.species == species &&
            _key(animal.tag) == serial)
          animal,
    ];
  }
  if (!_lastDigits.hasMatch(number)) return const [];
  return [
    for (final animal in herd)
      if (_key(animal.tag).endsWith(number) ||
          _key(animal.inzh ?? '').endsWith(number))
        animal,
  ];
}

/// Finds the mothers or the fathers that are written on the cards of animals.
class Parents {
  Parents(
    Sex sex, {
    required Iterable<HerdEntry> herd,
    required Iterable<HerdEntry> left,
  }) : _herd = _Numbers(herd.where((animal) => animal.sex == sex)),
       _left = _Numbers(left.where((animal) => animal.sex == sex));

  final _Numbers _herd;
  final _Numbers _left;

  /// Those with this [number]. An animal that left the herd is given only when
  /// nobody in the herd has it.
  ///
  /// The last digits are not enough: a wrong parent is worse than none.
  List<HerdEntry> find(String number) {
    final here = _herd.find(number);
    return here.isNotEmpty ? here : _left.find(number);
  }
}

/// Animals by their whole numbers.
class _Numbers {
  _Numbers(Iterable<HerdEntry> animals) {
    void add(
      Map<String, List<HerdEntry>> to,
      String number,
      HerdEntry animal,
    ) => to.putIfAbsent(_key(number), () => []).add(animal);

    for (final animal in animals) {
      add(_tags, animal.tag, animal);
      if (animal.inzh case final inzh?) add(_inzh, inzh, animal);
      // They can differ only in how they were typed.
      for (final old in animal.oldTags.map(_key).toSet()) {
        add(_oldTags, old, animal);
      }
    }
  }

  final _tags = <String, List<HerdEntry>>{};
  final _inzh = <String, List<HerdEntry>>{};
  final _oldTags = <String, List<HerdEntry>>{};

  List<HerdEntry> find(String number) {
    final key = _key(number);
    return _tags[key] ?? _inzh[key] ?? _oldTags[key] ?? const [];
  }
}

final _lastDigits = RegExp(r'^[0-9]{4,}$');

String _key(String number) => withoutSpaces(number).toUpperCase();
