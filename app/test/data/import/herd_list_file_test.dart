import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app/data/export/spreadsheet.dart';
import 'package:app/data/import/herd_list_file.dart';
import 'package:app/domain/models/models.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List listFile(String name) =>
    File('test/data/import/files/$name').readAsBytesSync();

/// Rows as `{number: cells}`, the cells by the letters of their columns.
Map<int, Map<String, Object>> table(ListSheet sheet) => {
  for (final row in sheet.rows)
    row.number: {
      for (final MapEntry(:key, :value) in row.cells.entries)
        String.fromCharCode(0x41 + key): value,
    },
};

CalendarDate day(String iso) => CalendarDate.fromJson(iso);

void main() {
  group('Excel', () {
    test('a file with a title, empty rows and a hidden sheet', () async {
      final sheet = (await readHerdList(listFile('extract.xlsx'))).single;
      expect(sheet.name, 'Выписка');
      final rows = table(sheet);
      expect(rows.keys, [1, 2, 3, 4, 5, 6, 7, 9, 11]);
      expect(rows[1], {'A': 'Сведения о животных хозяйства'});
      expect(rows[3]!['G'], 'Дата рождения', reason: 'in one line');
      expect(rows[5], {
        'A': 1,
        'B': 'KZL110000003',
        'C': 'Крупный рогатый скот',
        'D': 'Казахская белоголовая',
        'E': 'красная',
        'F': 'самец',
        'G': day('2026-03-10'),
        'H': 'KZL110000001',
        'I': 'KZL110000002',
        'J': day('2026-03-25'),
      });
    });

    test('two sheets from LibreOffice', () async {
      final sheets = await readHerdList(listFile('two_sheets.xlsx'));
      expect(sheets.map((sheet) => sheet.name), ['Сиырлар', 'Қойлар']);
      expect(table(sheets.first)[3], {
        'A': '0413',
        'B': 'еркек',
        'C': '2026-03-02',
        'D': '0412',
      });
      expect(table(sheets.last)[2], {'A': '77', 'B': 'қошқар'});
    });

    test('numbers, formats and formulas from Excel', () async {
      final rows = table((await readHerdList(listFile('numbers.xlsx'))).single);
      expect(rows[2], {
        'A': '0412',
        'B': 'ж',
        'C': 'КРС',
        // The calendar of this file begins in 1904.
        'D': day('2021-04-15'),
        'E': 39807110000005,
      });
      expect(rows[3], {'A': 1200, 'B': 'самец (бык)', 'C': 'КРС'});
    });

    test('the file that this app makes', () async {
      final file = xlsxFile([
        ['Бирка', 'Родился', 'Вес'],
        ['0412', day('2020-02-29'), 512.5],
        [null, null, null],
        ['< & >', null, 0],
      ], sheet: 'Стадо');
      final sheet = (await readHerdList(file)).single;
      expect(sheet.name, 'Стадо');
      expect(table(sheet), {
        1: {'A': 'Бирка', 'B': 'Родился', 'C': 'Вес'},
        2: {'A': '0412', 'B': day('2020-02-29'), 'C': 512.5},
        4: {'A': '< & >', 'C': 0},
      });
    });

    test('what other programs may write', () async {
      final sheets = await readHerdList(
        _workbook(
          sheets:
              '<x:sheet name="Пусто" r:id="a"/>'
              '<x:sheet name="Список" r:id="b"/>',
          parts: {
            'a': '<x:worksheet><x:sheetData/></x:worksheet>',
            // No numbers of rows and cells, a prefix in every name.
            'b':
                '<x:worksheet><x:sheetData>'
                '<x:row><x:c t="s"><x:v>1</x:v></x:c><x:c t="s"><x:v>0</x:v></x:c></x:row>'
                '<x:row/>'
                '<x:row><x:c t="d"><x:v>2026-03-10T00:00:00</x:v></x:c><x:c/>'
                '<x:c t="b"><x:v>1</x:v></x:c><x:c s="1"><x:v>46091.5</x:v></x:c>'
                '<x:c s="2"><x:v>46091</x:v></x:c><x:c s="1"><x:v>1E10</x:v></x:c>'
                '<x:c t="s"><x:v>9</x:v></x:c></x:row>'
                '</x:sheetData><x:c><x:v>5</x:v></x:c></x:worksheet>',
          },
        ),
      );
      final sheet = sheets.single;
      expect(sheet.name, 'Список');
      expect(table(sheet), {
        // Without the hint how to read it aloud.
        1: {'A': 'Пол', 'B': 'Бирка №'},
        3: {
          'A': '2026-03-10T00:00:00',
          'C': '1',
          'D': day('2026-03-10'),
          // `дд` in a text of the format does not make it a date.
          'E': 46091,
          // Later than any date in Excel.
          'F': 1E10,
        },
      });
    });

    test('numbers and dates that are shown in a shorter way', () async {
      final sheet = (await readHerdList(
        _workbook(
          sheets: '<x:sheet name="1" r:id="a"/>',
          parts: {
            'a':
                '<x:worksheet><x:sheetData><x:row>'
                // `0000`, as Java programs write numbers.
                '<x:c s="3"><x:v>412.0</x:v></x:c>'
                '<x:c s="3"><x:v>3.9807110000005E13</x:v></x:c>'
                // `mmm-yy`, `mm.yyyy`, `yyyy` and `d mmm` for the first of
                // March, then the fifth of March as a month.
                '<x:c s="4"><x:v>46082</x:v></x:c>'
                '<x:c s="5"><x:v>46082</x:v></x:c>'
                '<x:c s="6"><x:v>46082</x:v></x:c>'
                '<x:c s="7"><x:v>46082</x:v></x:c>'
                '<x:c s="5"><x:v>46086</x:v></x:c>'
                // The first of January as a year and as a month.
                '<x:c s="6"><x:v>46023</x:v></x:c>'
                '<x:c s="5"><x:v>46023</x:v></x:c>'
                '</x:row></x:sheetData></x:worksheet>',
          },
        ),
      )).single;
      expect(table(sheet)[1], {
        'A': '0412',
        'B': '39807110000005',
        'C': '03.2026',
        'D': '03.2026',
        'E': '03.2026',
        'F': day('2026-03-01'),
        'G': day('2026-03-05'),
        'H': '2026',
        'I': '01.2026',
      });
    });

    test('other files are refused', () async {
      final zip = ZipEncoder().encodeBytes(
        Archive()..add(ArchiveFile.string('word/document.xml', '<a/>')),
      );
      for (final (name, bytes) in <(String, List<int>)>[
        ('a document', zip),
        ('a part of a file', listFile('extract.xlsx').sublist(0, 3000)),
        ('a table without a sheet', _workbook(sheets: '', parts: {})),
        (
          'broken XML',
          _workbook(
            sheets: '<x:sheet name="1" r:id="a"/>',
            parts: {'a': '<x:worksheet><x:sheetData><x:row'},
          ),
        ),
        ('the old Excel', [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, 0]),
        ('nothing', const []),
        ('spaces', utf8.encode(' \r\n ; ')),
      ]) {
        await expectLater(
          readHerdList(Uint8List.fromList(bytes)),
          throwsA(isA<UnreadableListException>()),
          reason: name,
        );
      }
    });
  });

  group('CSV', () {
    Future<Map<int, Map<String, Object>>> read(List<int> bytes) async =>
        table((await readHerdList(Uint8List.fromList(bytes))).single);

    test('from Excel on Windows', () async {
      expect(await read(listFile('windows.csv')), {
        1: {
          'A': '№',
          'B': 'Бирка',
          'C': 'Вид',
          'D': 'Пол',
          'E': 'Дата рождения',
          'F': 'Отец',
          'G': 'Примечание',
        },
        2: {
          'A': '1',
          'B': '0412',
          'C': 'КРС',
          'D': 'самка',
          'E': '15.04.2021',
          'F': 'Батыр "Второй"',
          'G': 'спокойная; дойная',
        },
        3: {'A': '2', 'B': '0413', 'C': 'КРС', 'D': 'самец', 'E': '02.03.2026'},
      });
    });

    test('the file that this app makes', () async {
      final file = csvFile([
        ['Бирка', 'Вес, кг'],
        ['0412', 512.5],
        ['a;b\nc', null],
      ]);
      expect(await read(file), {
        1: {'A': 'Бирка', 'B': 'Вес, кг'},
        2: {'A': '0412', 'B': '512,5'},
        3: {'A': 'a;b c'},
      });
    });

    test('commas, tabs and any ends of lines', () async {
      for (final separator in [',', '\t']) {
        expect(
          await read(
            utf8.encode(
              'Сырға$separatorЖынысы\n'
              '\r\n'
              '"04${separator}12"$separator Ұрғашы \r'
              '0413$separator'
              '5"',
            ),
          ),
          {
            1: {'A': 'Сырға', 'B': 'Жынысы'},
            3: {'A': separator == ',' ? '04,12' : '04 12', 'B': 'Ұрғашы'},
            4: {'A': '0413', 'B': '5"'},
          },
        );
      }
    });

    test('a quote that is never closed would hide the rest', () {
      expect(
        read(utf8.encode('Бирка;Пол\n"0412;ж\n0413;ж')),
        throwsA(isA<UnreadableListException>()),
      );
    });
  });
}

/// A small workbook. The names of its files are not the usual ones.
Uint8List _workbook({
  required String sheets,
  required Map<String, String> parts,
}) {
  const main =
      'xmlns:x="http://purl.oclc.org/ooxml/spreadsheetml/main" '
      'xmlns:r="http://purl.oclc.org/ooxml/officeDocument/relationships"';
  const type = 'http://purl.oclc.org/ooxml/officeDocument/relationships';
  String link(String id, String type, String target) =>
      '<Relationship Id="$id" Type="$type" Target="$target"/>';
  final files = {
    '_rels/.rels':
        '<Relationships>${link('1', '$type/officeDocument', 'book/main.xml')}'
        '</Relationships>',
    'book/main.xml':
        '\uFEFF<x:workbook $main><x:sheets>$sheets</x:sheets></x:workbook>',
    'book/_rels/main.xml.rels':
        '<Relationships>'
        '${[for (final id in parts.keys) link(id, '$type/worksheet', 'pages/$id.xml')].join()}'
        '${link('s', '$type/sharedStrings', '/Book/texts.xml')}'
        '${link('f', '$type/styles', 'formats.xml')}'
        '</Relationships>',
    'book/texts.xml':
        '<x:sst $main><x:si><x:t>Бирка</x:t><x:r><x:t xml:space="preserve"> №</x:t></x:r></x:si>'
        '<x:si><x:r><x:t>По</x:t></x:r><x:r><x:t><![CDATA[л_x000D_]]></x:t></x:r>'
        '<x:rPh><x:t>вслух</x:t></x:rPh></x:si><x:si/></x:sst>',
    'book/formats.xml':
        '<x:styleSheet $main><x:numFmts>'
        '<x:numFmt numFmtId="170" formatCode="0&quot; дд&quot;\\д"/>'
        '<x:numFmt numFmtId="171" formatCode="0000"/>'
        '<x:numFmt numFmtId="172" formatCode="[\$-419]mm.yyyy;@"/>'
        '<x:numFmt numFmtId="173" formatCode="yyyy"/></x:numFmts>'
        '<x:cellStyleXfs><x:xf numFmtId="14"/></x:cellStyleXfs>'
        '<x:cellXfs><x:xf/><x:xf numFmtId="14"/><x:xf numFmtId="170"/>'
        '<x:xf numFmtId="171"/><x:xf numFmtId="17"/><x:xf numFmtId="172"/>'
        '<x:xf numFmtId="173"/><x:xf numFmtId="16"/></x:cellXfs>'
        '</x:styleSheet>',
    for (final MapEntry(:key, :value) in parts.entries)
      'book/pages/$key.xml': value,
  };
  final archive = Archive();
  files.forEach((name, text) => archive.add(ArchiveFile.string(name, text)));
  return ZipEncoder().encodeBytes(archive);
}
