import 'package:app/data/import/herd_list_file.dart';

/// The rows of a table. Empty ones keep their numbers, like in a file.
List<ListRow> rowsOf(List<List<Object?>> cells) => [
  for (final (y, row) in cells.indexed)
    if (row.any((cell) => cell != null))
      ListRow(y + 1, {for (final (x, cell) in row.indexed) x: ?cell}),
];
