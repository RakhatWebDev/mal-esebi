import 'dart:math';

import '../data/repositories/animal_repository.dart';

/// Orders tags the way people read them: numbers by value (`9`, `77`, `0412`,
/// `1200`), also inside a tag (`A-9`, `A-10`). Upper and lower case are equal.
int compareTags(String a, String b) => _TagKey(a).compareTo(_TagKey(b));

/// [items] in the order of [compareTags].
///
/// Faster than `sort(compareTags)` for a whole herd: every tag is taken apart
/// once and not in every comparison.
List<T> sortedByTag<T>(Iterable<T> items, String Function(T item) tagOf) {
  final keyed = [for (final item in items) (_TagKey(tagOf(item)), item)]
    ..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, item) in keyed) item];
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
final _part = RegExp('([0-9]+)|[^0-9]+');
final _leadingZeros = RegExp('^0+');

/// A tag split into numbers and the text between them.
class _TagKey implements Comparable<_TagKey> {
  _TagKey(this.tag)
    : parts = [
        for (final match in _part.allMatches(tag.toLowerCase()))
          (text: match[0]!, number: match[1]?.replaceFirst(_leadingZeros, '')),
      ];

  final String tag;

  /// `number` has no leading zeros and is null for a part that is not a number.
  final List<({String text, String? number})> parts;

  @override
  int compareTo(_TagKey other) {
    for (var i = 0; i < min(parts.length, other.parts.length); i++) {
      final order = _comparePart(parts[i], other.parts[i]);
      if (order != 0) return order;
    }
    final byLength = parts.length.compareTo(other.parts.length);
    // `0412` and `412` are different tags: keep their order the same always.
    return byLength != 0 ? byLength : tag.compareTo(other.tag);
  }

  static int _comparePart(
    ({String text, String? number}) a,
    ({String text, String? number}) b,
  ) {
    final (left, right) = (a.number, b.number);
    if (left == null || right == null) return a.text.compareTo(b.text);
    final byLength = left.length.compareTo(right.length);
    return byLength != 0 ? byLength : left.compareTo(right);
  }
}
