import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../domain/models/models.dart';

// Rows of a table. The first one has the names of the columns. A cell is a
// String, a num, a CalendarDate or null.

/// A table for other programs. Written the way Excel expects it on a phone or a
/// computer with Russian or Kazakh settings: with a comma it would put a whole
/// row in one cell, with a dot it would take 12.5 for the 12th of May.
Uint8List csvFile(List<List<Object?>> rows) {
  String text(Object? cell) => switch (cell) {
    null => '',
    num() => '$cell'.replaceFirst(RegExp(r'\.0$'), '').replaceFirst('.', ','),
    CalendarDate(:final year, :final month, :final day) =>
      '${'$day'.padLeft(2, '0')}.${'$month'.padLeft(2, '0')}.$year',
    _ => '$cell',
  };
  String quoted(String text) => text.contains(RegExp('[;"\r\n]'))
      ? '"${text.replaceAll('"', '""')}"'
      : text;
  final lines = [
    for (final row in rows) '${row.map(text).map(quoted).join(';')}\r\n',
  ];
  // Without the mark at the start Excel does not see that it is UTF-8.
  return utf8.encode('\uFEFF${lines.join()}');
}

/// A table for Excel. Unlike CSV it keeps the zero of the tag 0412.
Uint8List xlsxFile(List<List<Object?>> rows, {required String sheet}) {
  final archive = Archive();
  final texts = <String, int>{};
  final worksheet = _worksheet(rows, texts);
  void add(String name, String xml) => archive.add(
    ArchiveFile.string(
      name,
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n$xml',
    ),
  );
  add('[Content_Types].xml', _contentTypes);
  add('_rels/.rels', _packageLinks);
  add('xl/workbook.xml', _workbook(sheet));
  add('xl/_rels/workbook.xml.rels', _workbookLinks);
  add('xl/styles.xml', _styles);
  add('xl/sharedStrings.xml', _sharedStrings(texts, worksheet));
  add('xl/worksheets/sheet1.xml', worksheet);
  return ZipEncoder().encodeBytes(archive);
}

const _main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const _links = 'http://schemas.openxmlformats.org/package/2006/relationships';
const _office =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _types = 'application/vnd.openxmlformats-officedocument.spreadsheetml';

const _contentTypes =
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/xl/workbook.xml" ContentType="$_types.sheet.main+xml"/>'
    '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="$_types.worksheet+xml"/>'
    '<Override PartName="/xl/styles.xml" ContentType="$_types.styles+xml"/>'
    '<Override PartName="/xl/sharedStrings.xml" ContentType="$_types.sharedStrings+xml"/>'
    '</Types>';

const _packageLinks =
    '<Relationships xmlns="$_links">'
    '<Relationship Id="rId1" Type="$_office/officeDocument" Target="xl/workbook.xml"/>'
    '</Relationships>';

const _workbookLinks =
    '<Relationships xmlns="$_links">'
    '<Relationship Id="rId1" Type="$_office/worksheet" Target="worksheets/sheet1.xml"/>'
    '<Relationship Id="rId2" Type="$_office/styles" Target="styles.xml"/>'
    '<Relationship Id="rId3" Type="$_office/sharedStrings" Target="sharedStrings.xml"/>'
    '</Relationships>';

// Cell formats by number: 0 usual, 1 the names of the columns, 2 a date.
const _styles =
    '<styleSheet xmlns="$_main">'
    '<numFmts count="1"><numFmt numFmtId="164" formatCode="dd\\.mm\\.yyyy"/></numFmts>'
    '<fonts count="2">'
    '<font><sz val="11"/><name val="Calibri"/></font>'
    '<font><b/><sz val="11"/><name val="Calibri"/></font>'
    '</fonts>'
    '<fills count="2"><fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill></fills>'
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="3">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
    '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
    '</styleSheet>';

String _workbook(String sheet) =>
    '<workbook xmlns="$_main" xmlns:r="$_office"><sheets>'
    '<sheet name="${_escaped(sheet, HtmlEscapeMode.attribute)}" sheetId="1" r:id="rId1"/>'
    '</sheets></workbook>';

/// The texts of all the cells, which have only the number of their text. A cell
/// may also hold the text itself, but Apple shows such a cell as empty.
String _sharedStrings(Map<String, int> texts, String worksheet) =>
    '<sst xmlns="$_main" count="${' t="s"'.allMatches(worksheet).length}" '
    'uniqueCount="${texts.length}">'
    '${[
      for (final text in texts.keys) '<si><t xml:space="preserve">$text</t></si>', //
    ].join()}'
    '</sst>';

/// Adds the texts of the cells to [texts] with their numbers.
String _worksheet(List<List<Object?>> rows, Map<String, int> texts) {
  final columns = rows.map((row) => row.length).reduce(max);
  final widths = List.filled(columns, 0);
  final cells = StringBuffer();
  for (final (y, row) in rows.indexed) {
    cells.write('<row r="${y + 1}">');
    for (final (x, cell) in row.indexed) {
      widths[x] = max(widths[x], '${cell ?? ''}'.length);
      cells.write(_cell('${_column(x)}${y + 1}', cell, texts, isName: y == 0));
    }
    cells.write('</row>');
  }
  return '<worksheet xmlns="$_main">'
      // The names of the columns stay on the screen.
      '<sheetViews><sheetView workbookViewId="0">'
      '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
      '</sheetView></sheetViews>'
      '<cols>${[
        for (final (x, width) in widths.indexed) '<col min="${x + 1}" max="${x + 1}" width="${min(width + 3, 40)}" customWidth="1"/>', //
      ].join()}</cols>'
      '<sheetData>$cells</sheetData>'
      '<autoFilter ref="A1:${_column(columns - 1)}${rows.length}"/>'
      '</worksheet>';
}

String _cell(
  String place,
  Object? cell,
  Map<String, int> texts, {
  required bool isName,
}) => switch (cell) {
  null => '',
  num() => '<c r="$place"><v>$cell</v></c>',
  CalendarDate() =>
    '<c r="$place" s="2"><v>${cell.daysSince(_dayZero)}</v></c>',
  _ =>
    '<c r="$place"${isName ? ' s="1"' : ''} t="s">'
        '<v>${texts.putIfAbsent(_escaped('$cell'), () => texts.length)}</v></c>',
};

/// Excel counts days from here.
final _dayZero = CalendarDate(1899, 12, 30);

/// `A` for 0, `Z` for 25, `AA` for 26.
String _column(int index) =>
    (index < 26 ? '' : _column(index ~/ 26 - 1)) +
    String.fromCharCode(0x41 + index % 26);

String _escaped(String text, [HtmlEscapeMode mode = HtmlEscapeMode.element]) =>
    HtmlEscape(mode).convert(text.replaceAll(_notInXml, ''));

final _notInXml = RegExp('[\u0000-\u0008\u000B\u000C\u000E-\u001F]');
