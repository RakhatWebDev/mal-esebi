import 'dart:typed_data';

import 'herd_list_csv.dart';
import 'herd_list_xlsx.dart';

/// A sheet of a workbook. A CSV file has one, without a name.
class ListSheet {
  const ListSheet(this.name, this.rows);

  final String name;

  /// Only the rows with something in them.
  final List<ListRow> rows;
}

class ListRow {
  const ListRow(this.number, this.cells);

  /// The number that Excel shows to the left of the row.
  final int number;

  /// Cells with something in them by their column, from 0: a String without
  /// needless spaces, a num or a CalendarDate.
  final Map<int, Object> cells;
}

/// The file is not a table that this app can read.
class UnreadableListException implements Exception {
  const UnreadableListException(this.reason);

  final Object reason;

  @override
  String toString() => 'Not a table: $reason';
}

/// Reads an Excel workbook (.xlsx) or a CSV file and tells them apart by what
/// is inside: messengers lose the names of files. Gives the sheets that have
/// something in them, at least one.
///
/// Throws [UnreadableListException].
Future<List<ListSheet>> readHerdList(Uint8List file) async {
  final List<ListSheet> sheets;
  try {
    sheets =
        file.length > 1 &&
            file[0] == 0x50 &&
            file[1] ==
                0x4B // PK
        ? await readXlsx(file, Pauses())
        : [ListSheet('', readCsv(file))];
  } on UnreadableListException {
    rethrow;
  } on Object catch (error) {
    // The other files that begin like a workbook end in many different ways.
    throw UnreadableListException(error);
  }
  final filled = [
    for (final sheet in sheets)
      if (sheet.rows.isNotEmpty) sheet,
  ];
  if (filled.isEmpty) throw const UnreadableListException('empty');
  return filled;
}

/// Lets the screen be drawn during long work: a browser does both in turn.
class Pauses {
  final _sinceLast = Stopwatch()..start();

  static const _work = Duration(milliseconds: 12);

  bool get isDue => _sinceLast.elapsed > _work;

  Future<void> take() async {
    await Future<void>.delayed(Duration.zero);
    _sinceLast.reset();
  }
}

/// [raw] in one line without needless spaces. Null when nothing is left.
String? cellText(String raw) {
  final text = raw.replaceAll(_spaces, ' ').trim();
  return text.isEmpty ? null : text;
}

final _spaces = RegExp(r'\s+');
