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
          'xl/worksheets/sheet1.xml',
        ]),
      );
      expect(parts['xl/workbook.xml'], contains('name="Стадо &amp; Ко"'));
    });

    test('keeps a tag as text, with its zero', () {
      expect(
        sheet,
        contains(
          '<c r="A2" t="inlineStr">'
          '<is><t xml:space="preserve">0412</t></is></c>',
        ),
      );
    });

    test('has real numbers and dates', () {
      // Days from 30 December 1899.
      expect(sheet, contains('<c r="B2" s="2"><v>44489</v></c>'));
      expect(sheet, contains('<c r="C2"><v>512.5</v></c>'));
    });

    test('escapes text and skips empty cells', () {
      expect(sheet, contains('A&amp;B &lt;"7"&gt;'));
      expect(sheet, isNot(contains('r="B3"')));
    });

    test('leaves out characters that XML does not allow', () {
      final parts = _parts(
        xlsxFile(sheet: 'x', [
          ['a\u0000\u000Bb\tc'],
        ]),
      );
      expect(parts['xl/worksheets/sheet1.xml'], contains('>ab\tc<'));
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
