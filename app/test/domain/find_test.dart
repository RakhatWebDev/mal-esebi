import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/find.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  List<String> tags(Iterable<HerdEntry> found) => [
    for (final animal in found) animal.tag,
  ];

  group('a number', () {
    List<String> find(List<HerdEntry> herd, String text) =>
        tags(findByNumber(herd, text));

    test('is a tag before anything else', () {
      final herd = [
        entry('1', oldTags: ['0412']),
        entry('2', inzh: '0412'),
        entry('10412'),
        entry('0412'),
      ];
      expect(find(herd, '0412'), ['0412']);
    });

    test('is a state number before an old tag', () {
      final herd = [
        entry('1', oldTags: ['KZL112345678']),
        entry('2', inzh: 'KZL112345678'),
      ];
      expect(find(herd, 'KZL112345678'), ['2']);
    });

    test('is an old tag before the last digits', () {
      final herd = [
        entry('1', inzh: 'KZL112340412'),
        entry('2', oldTags: ['7', '0412']),
      ];
      expect(find(herd, '0412'), ['2']);
    });

    test('is the last digits of a tag or of a state number', () {
      final herd = [
        entry('1', inzh: 'KZL112345678'),
        entry('KZ-5678'),
        entry('3', inzh: 'KZL156781234'),
        entry('4', oldTags: ['95678']),
      ];
      expect(find(herd, '5678'), ['1', 'KZ-5678']);
      expect(find(herd, '12345678'), ['1']);
    });

    test('has at least four last digits', () {
      final herd = [entry('1', inzh: 'KZL112345678')];
      expect(find(herd, '678'), isEmpty);
      expect(find(herd, 'L112345678'), isEmpty);
    });

    test('gives every animal that has it', () {
      final herd = [entry('0412'), entry('7'), entry('0412')];
      expect(find(herd, '0412'), ['0412', '0412']);
    });

    test('can be typed in any case and with spaces', () {
      final herd = [
        entry('қ-12'),
        entry('2', inzh: 'KZL112345678', oldTags: ['a7']),
      ];
      expect(find(herd, ' Қ-12 '), ['қ-12']);
      expect(find(herd, 'kzl1 1234 5678'), ['2']);
      expect(find(herd, 'A7'), ['2']);
    });

    test('gives an animal once when its old tags are the same', () {
      final herd = [
        entry('15', oldTags: ['a7', 'A7', 'A 7']),
      ];
      expect(find(herd, 'a7'), ['15']);
    });

    test('that nobody has finds nothing', () {
      final herd = [entry('0412', inzh: 'KZL112345678')];
      expect(find(herd, '9999'), isEmpty);
      expect(find(herd, ''), isEmpty);
      expect(find(herd, '  '), isEmpty);
    });

    // The serial number is printed on the tag, and people write only it down.
    group('of a scanned tag', () {
      test('finds the animal that has only its serial number', () {
        final herd = [entry('12345678'), entry('5678')];
        expect(find(herd, 'KZL112345678'), ['12345678']);
      });

      test('does not find one that is known to have another number', () {
        final herd = [
          entry('12345678', species: Species.sheep),
          entry('7', inzh: 'KZL212345678'),
        ];
        expect(find(herd, 'KZL112345678'), isEmpty);
        expect(find(herd, 'KZL212345678'), ['7']);
        expect(
          find([entry('12345678', inzh: 'KZB112345678')], 'KZL112345678'),
          isEmpty,
        );
      });

      test('finds a sheep by the serial number', () {
        final herd = [entry('12345678', species: Species.sheep)];
        expect(find(herd, 'KZL212345678'), ['12345678']);
      });
    });
  });

  group('a parent', () {
    test('is looked for in the herd, then among those that left', () {
      final herd = [
        entry('1', oldTags: ['0412']),
        entry('2', inzh: 'KZL112345678'),
      ];
      final left = [
        entry('0412', left: '2026-11-01'),
        entry('0500', left: '2026-11-01'),
      ];
      final mothers = Parents(Sex.female, herd: herd, left: left);
      expect(tags(mothers.find('0412')), ['1']);
      expect(tags(mothers.find('KZL112345678')), ['2']);
      expect(tags(mothers.find('0500')), ['0500']);
    });

    test('is not found by the last digits', () {
      final mothers = Parents(
        Sex.female,
        herd: [entry('10412')],
        left: [entry('20412', left: '2026-11-01')],
      );
      expect(mothers.find('0412'), isEmpty);
    });

    test('has the right sex', () {
      final herd = [
        entry('0412', sex: Sex.male),
        entry('1', oldTags: ['0412']),
      ];
      expect(tags(Parents(Sex.female, herd: herd, left: []).find('0412')), [
        '1',
      ]);
      expect(tags(Parents(Sex.male, herd: herd, left: []).find('0412')), [
        '0412',
      ]);
    });
  });
}
