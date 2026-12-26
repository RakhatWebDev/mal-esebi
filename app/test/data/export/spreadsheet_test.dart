import 'dart:convert';

import 'package:app/data/export/spreadsheet.dart';
import 'package:app/domain/models/models.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

final _rows = [
  ['Бирка', 'Туған күні', 'Вес, кг'],
  ['0412', CalendarDate(2021, 10, 20), 512.5],
  ['A&B <"7">', null, 400.0],
];

Map<String, String> _parts(List<int> xlsx) => {
  for (final file in ZipDecoder().decodeBytes(xlsx))
    file.name: utf8.decode(file.content),
};

void main() {
  group('CSV', () {
    String csv(List<List<Object?>> rows) => utf8.decode(
      csvFile(rows).skip(3).toList(), // The mark of UTF-8.
    );

    test('is what Excel in Kazakhstan opens as a table', () {
      expect(csvFile(_rows).take(3), [0xEF, 0xBB, 0xBF]);
      expect(
        csv(_rows),
        'Бирка;Туған күні;Вес, кг\r\n'
        '0412;20.10.2021;512,5\r\n'
        '"A&B <""7"">";;400\r\n',
      );
    });

    test('keeps separators and line breaks inside a value', () {
      expect(
        csv([
          ['a;b', 'в две\nстроки'],
        ]),
        '"a;b";"в две\nстроки"\r\n',
      );
    });
  });

  group('XLSX', () {
    /// The text of a cell as XML has it. Apple shows no text that is written in
    /// the sheet itself, so it is in a list of its own.
    String text(Map<String, String> parts, String place) {
      final index = RegExp('<c r="$place"[^>]* t="s"><v>(\\d+)</v></c>')
          .firstMatch(parts['xl/worksheets/sheet1.xml']!)![1]!;
      final all = RegExp('<si><t xml:space="preserve">(.*?)</t></si>')
          .allMatches(parts['xl/sharedStrings.xml']!);
      return all.elementAt(int.parse(index))[1]!;
    }

    final parts = _parts(xlsxFile(sheet: 'Стадо & Ко', _rows));
    final sheet = parts['xl/worksheets/sheet1.xml']!;

    test('has every part that a workbook needs', () {
      expect(
        parts.keys,
        unorderedEquals([
          '[Content_Types].xml',
          '_rels/.rels',
          'xl/workbook.xml',
          'xl/_rels/workbook.xml.rels',
          'xl/styles.xml',
          'xl/sharedStrings.xml',
          'xl/worksheets/sheet1.xml',
        ]),
      );
      expect(parts['xl/workbook.xml'], contains('name="Стадо &amp; Ко"'));
    });

    test('has parts that find each other', () {
      List<String> all(String part, String pattern) => [
        for (final match in RegExp(pattern).allMatches(parts[part]!)) match[1]!,
      ];
      expect(all('_rels/.rels', 'Target="(.*?)"'), ['xl/workbook.xml']);
      final links = all('xl/_rels/workbook.xml.rels', 'Target="(.*?)"');
      expect(links, hasLength(3));
      expect(parts.keys, containsAll(links.map((link) => 'xl/$link')));
      expect(
        all('xl/_rels/workbook.xml.rels', ' Id="(.*?)"'),
        contains(all('xl/workbook.xml', 'r:id="(.*?)"').single),
      );
      expect(
        parts.keys,
        containsAll(all('[Content_Types].xml', 'PartName="/(.*?)"')),
      );
      final formats = all('xl/styles.xml', '<cellXfs count="(.*?)"').single;
      for (final format in all('xl/worksheets/sheet1.xml', ' s="(.*?)"')) {
        expect(int.parse(format), lessThan(int.parse(formats)));
      }
    });

    test('keeps a tag as text, with its zero', () {
      expect(text(parts, 'A2'), '0412');
      expect(text(parts, 'B1'), 'Туған күні');
    });

    test('writes the same text once', () {
      final parts = _parts(
        xlsxFile(sheet: 'x', [
          ['Вид'],
          ['КРС'],
          ['КРС'],
        ]),
      );
      expect(text(parts, 'A3'), 'КРС');
      expect('КРС'.allMatches(parts['xl/sharedStrings.xml']!), hasLength(1));
      expect(
        parts['xl/sharedStrings.xml'],
        contains('count="3" uniqueCount="2"'),
      );
    });

    test('has real numbers and dates', () {
      // Days from 30 December 1899.
      expect(sheet, contains('<c r="B2" s="2"><v>44489</v></c>'));
      expect(sheet, contains('<c r="C2"><v>512.5</v></c>'));
    });

    test('escapes text and skips empty cells', () {
      expect(text(parts, 'A3'), 'A&amp;B &lt;"7"&gt;');
      expect(sheet, isNot(contains('r="B3"')));
    });

    test('leaves out characters that XML does not allow', () {
      final parts = _parts(
        xlsxFile(sheet: 'x', [
          ['a\u0000\u000Bb\tc'],
        ]),
      );
      expect(text(parts, 'A1'), 'ab\tc');
    });

    test('goes on after column Z', () {
      final parts = _parts(
        xlsxFile(sheet: 'x', [
          [for (var i = 0; i < 28; i++) i],
        ]),
      );
      expect(parts['xl/worksheets/sheet1.xml'], contains('r="AB1"'));
    });
  });
}
