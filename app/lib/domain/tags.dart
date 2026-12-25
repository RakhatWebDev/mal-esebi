import 'dart:math';

import '../data/repositories/animal_repository.dart';

/// Orders tags the way people read them: numbers by value (`9`, `77`, `0412`,
/// `1200`), also inside a tag (`A-9`, `A-10`). Upper and lower case are equal.
int compareTags(String a, String b) {
  final left = _parts(a);
  final right = _parts(b);
  for (var i = 0; i < min(left.length, right.length); i++) {
    final order = _comparePart(left[i], right[i]);
    if (order != 0) return order;
  }
  final byLength = left.length.compareTo(right.length);
  // `0412` and `412` are different tags: keep their order the same every time.
  return byLength != 0 ? byLength : a.compareTo(b);
}

/// Tags of [count] animals in a row, the first of them [first].
///
/// Leading zeros are kept: `0400` and 120 give `0400` … `0519`.
///
/// Throws [FormatException] when [first] is not a whole number and
/// [RangeError] when [count] is not from 1 to [AnimalRepository.maxBatch].
List<String> tagRange(String first, int count) {
  final digits = first.trim();
  if (!_number.hasMatch(digits)) throw FormatException('Not a number', first);
  RangeError.checkValueInInterval(count, 1, AnimalRepository.maxBatch, 'count');
  // Electronic tags are longer than what an int holds in the browser.
  final start = BigInt.parse(digits);
  return [
    for (var i = 0; i < count; i++)
      '${start + BigInt.from(i)}'.padLeft(digits.length, '0'),
  ];
}

final _number = RegExp(r'^[0-9]+$');
final _part = RegExp('[0-9]+|[^0-9]+');
final _leadingZeros = RegExp('^0+');

List<String> _parts(String tag) => [
  for (final match in _part.allMatches(tag.toLowerCase())) match[0]!,
];

int _comparePart(String a, String b) {
  if (!_number.hasMatch(a) || !_number.hasMatch(b)) return a.compareTo(b);
  final left = a.replaceFirst(_leadingZeros, '');
  final right = b.replaceFirst(_leadingZeros, '');
  final byLength = left.length.compareTo(right.length);
  return byLength != 0 ? byLength : left.compareTo(right);
}
