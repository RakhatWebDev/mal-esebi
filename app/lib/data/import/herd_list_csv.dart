import 'dart:convert';
import 'dart:typed_data';

import 'herd_list_file.dart';

/// Reads CSV in UTF-8 or Windows-1251 with any of the usual separators.
List<ListRow> readCsv(Uint8List file) {
  final text = _decode(file);
  // Files of other kinds have these.
  if (text.contains('\u0000')) throw const UnreadableListException('binary');
  return _rows(text, _separator(text));
}

String _decode(Uint8List file) {
  try {
    return utf8.decode(file); // Also leaves out the mark at the start.
  } on FormatException {
    return String.fromCharCodes([
      for (final byte in file)
        byte < 0x80 ? byte : _windows1251.codeUnitAt(byte - 0x80),
    ]);
  }
}

const _windows1251 =
    'ЂЃ‚ѓ„…†‡€‰Љ‹ЊЌЋЏђ‘’“”•–—\uFFFD™љ›њќћџ'
    '\u00A0ЎўЈ¤Ґ¦§Ё©Є«¬\u00AD®Ї°±Ііґµ¶·ё№є»јЅѕї'
    'АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдежзийклмнопрстуфхцчшщъыьэюя';

/// The one that the first lines have most of, not counting quoted text.
String _separator(String text) {
  final counts = {';': 0, ',': 0, '\t': 0};
  var lines = 0;
  var isQuoted = false;
  for (var i = 0; i < text.length && lines < 20; i++) {
    final char = text[i];
    if (char == '"') isQuoted = !isQuoted;
    if (isQuoted) continue;
    if (char == '\n') lines++;
    if (counts[char] case final count?) counts[char] = count + 1;
  }
  return counts.keys.reduce((a, b) => counts[b]! > counts[a]! ? b : a);
}

List<ListRow> _rows(String text, String separator) {
  final rows = <ListRow>[];
  var number = 1;
  var cells = <int, Object>{};
  var column = 0;
  final cell = StringBuffer();
  var isQuoted = false;

  void endCell() {
    if (cellText('$cell') case final text?) cells[column] = text;
    cell.clear();
    column++;
  }

  void endRow() {
    endCell();
    if (cells.isNotEmpty) rows.add(ListRow(number, cells));
    number++;
    cells = {};
    column = 0;
  }

  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    final next = i + 1 < text.length ? text[i + 1] : '';
    if (isQuoted) {
      if (char != '"') {
        cell.write(char);
      } else if (next == '"') {
        cell.write(char);
        i++;
      } else {
        isQuoted = false;
      }
    } else if (char == '"' && cell.isEmpty) {
      isQuoted = true;
    } else if (char == separator) {
      endCell();
    } else if (char == '\n' || char == '\r') {
      if (char == '\r' && next == '\n') i++;
      endRow();
    } else {
      cell.write(char);
    }
  }
  if (isQuoted) throw const UnreadableListException('a quote is not closed');
  endRow();
  return rows;
}
