import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml_events.dart';

import '../../domain/models/models.dart';
import 'herd_list_file.dart';
import 'herd_list_values.dart';

// The parts of a workbook and what is in them:
// https://ecma-international.org/publications-and-standards/standards/ecma-376/

/// Reads the sheets of a workbook that are not hidden.
Future<List<ListSheet>> readXlsx(Uint8List file, Pauses pauses) async {
  final package = _Package(file);
  final book = package.links('').ofType('officeDocument').first;
  final links = package.links(book);
  final names = <({String name, String path})>[];
  var countsFrom1904 = false;
  for (final tag in package.tags(book)) {
    switch (tag.localName) {
      case 'workbookPr':
        countsFrom1904 = const {'1', 'true'}.contains(tag['date1904']);
      case 'sheet' when !(tag['state'] ?? '').toLowerCase().contains('hidden'):
        names.add((name: tag['name'] ?? '', path: links.byId[tag['id']]!));
    }
  }
  final texts = [
    for (final path in links.ofType('sharedStrings'))
      ...await _sharedTexts(package.events(path), pauses),
  ];
  final formats = [
    for (final path in links.ofType('styles')) ..._formats(package.tags(path)),
  ];
  return [
    for (final (:name, :path) in names)
      ListSheet(
        name,
        await _Sheet(
          texts: texts,
          formats: formats,
          dayZero: countsFrom1904
              ? CalendarDate(1904, 1, 1)
              : CalendarDate(1899, 12, 30),
        ).read(package.events(path), pauses),
      ),
  ];
}

/// The files inside of a workbook, by their paths.
class _Package {
  _Package(Uint8List file)
    : _files = {
        for (final part in ZipDecoder().decodeBytes(file))
          if (part.isFile) part.name.toLowerCase(): part,
      };

  final Map<String, ArchiveFile> _files;

  Iterable<XmlEvent> events(String path) {
    final bytes = _files[path.toLowerCase()]!.readBytes()!;
    return parseEvents(utf8.decode(bytes));
  }

  Iterable<XmlStartElementEvent> tags(String path) =>
      events(path).whereType<XmlStartElementEvent>();

  /// What the file at [path] refers to. An empty path is the whole workbook.
  _Links links(String path) {
    final slash = path.lastIndexOf('/') + 1;
    final folder = path.substring(0, slash);
    final links = '${folder}_rels/${path.substring(slash)}.rels';
    return _Links([
      if (_files.containsKey(links.toLowerCase()))
        for (final tag in tags(links))
          if (tag.localName == 'Relationship')
            (
              id: tag['Id'],
              type: tag['Type'] ?? '',
              path: Uri(path: '/$folder')
                  .resolve(tag['Target'] ?? '')
                  .path
                  .substring(1),
            ),
    ]);
  }
}

class _Links {
  _Links(this._all);

  final List<({String? id, String type, String path})> _all;

  late final byId = {for (final link in _all) link.id: link.path};

  /// The files whose type ends with [name]: the beginning of the type depends
  /// on the program.
  Iterable<String> ofType(String name) => [
    for (final link in _all)
      if (link.type.endsWith('/$name')) link.path,
  ];
}

extension on XmlStartElementEvent {
  /// The attribute with this name, whatever its prefix is.
  String? operator [](String name) => attributes
      .where((attribute) => attribute.localName == name)
      .firstOrNull
      ?.value;
}

/// Collects the text inside of the element `t`, which can be in several parts.
/// The hints for reading aloud (`rPh`) are not a part of it.
class _Text {
  final _text = StringBuffer();
  var _isIn = false;
  var _isHint = false;

  void clear() => _text.clear();

  void add(XmlEvent event) {
    switch (event) {
      case XmlStartElementEvent(isSelfClosing: false, localName: 't'):
        _isIn = !_isHint;
      case XmlStartElementEvent(isSelfClosing: false, localName: 'rPh'):
        _isHint = true;
      case XmlEndElementEvent(localName: 't'):
        _isIn = false;
      case XmlEndElementEvent(localName: 'rPh'):
        _isHint = false;
      case XmlTextEvent(:final value) || XmlCDATAEvent(:final value) when _isIn:
        _text.write(value);
    }
  }

  // Excel writes the end of a line from an old file this way.
  @override
  String toString() => '$_text'.replaceAll('_x000D_', ' ');
}

/// The texts that cells have only the number of.
Future<List<String>> _sharedTexts(
  Iterable<XmlEvent> events,
  Pauses pauses,
) async {
  final texts = <String>[];
  final text = _Text();
  for (final event in events) {
    text.add(event);
    switch (event) {
      case XmlStartElementEvent(localName: 'si', :final isSelfClosing):
        text.clear();
        if (isSelfClosing) texts.add('');
      case XmlEndElementEvent(localName: 'si'):
        texts.add('$text');
        if (pauses.isDue) await pauses.take();
    }
  }
  return texts;
}

/// What the format of a cell tells about the number in it.
class _Format {
  const _Format({
    this.isDate = false,
    this.hasDay = true,
    this.hasMonth = true,
    this.digits = 0,
  });

  factory _Format.ofCode(String code) {
    final letters = code.replaceAll(_quoted, '');
    return _Format(
      isDate: letters.contains(_dateLetter),
      hasDay: letters.contains(_dayLetter),
      hasMonth: letters.contains(_monthLetter),
      digits: _onlyZeros.hasMatch(code) ? code.length : 0,
    );
  }

  /// One of the formats that have no code in the file.
  factory _Format.ofId(int id) =>
      _Format(isDate: _isDateId(id), hasDay: id != _monthId);

  final bool isDate;

  /// Whether the cell shows the day and the month of its date.
  final bool hasDay;
  final bool hasMonth;

  /// Shorter numbers are shown with zeros in front: `0000` shows the tag 412 as
  /// 0412.
  final int digits;

  static const number = _Format();

  /// Some of those between them are times.
  static bool _isDateId(int id) =>
      id >= 14 && id <= 22 || id >= 27 && id <= 36 || id >= 50 && id <= 58;

  /// `mmm-yy`
  static const _monthId = 17;

  static final _quoted = RegExp(r'"[^"]*"|\\.|\[[^\]]*\]');
  // Some programs write the Russian letters that Excel shows.
  static final _dateLetter = RegExp('[dyдг]', caseSensitive: false);
  static final _dayLetter = RegExp('[dд]', caseSensitive: false);
  static final _monthLetter = RegExp('[mм]', caseSensitive: false);
  static final _onlyZeros = RegExp(r'^0+$');
}

/// The formats in the order in which cells refer to them.
List<_Format> _formats(Iterable<XmlStartElementEvent> tags) {
  final codes = <String?, _Format>{};
  final formats = <_Format>[];
  var isForCells = false;
  for (final tag in tags) {
    switch (tag.localName) {
      case 'numFmt':
        codes[tag['numFmtId']] = _Format.ofCode(tag['formatCode'] ?? '');
      case 'cellStyleXfs' || 'cellXfs' || 'cellStyles':
        isForCells = tag.localName == 'cellXfs';
      case 'xf' when isForCells:
        final id = tag['numFmtId'] ?? '0';
        formats.add(codes[id] ?? _Format.ofId(int.parse(id)));
    }
  }
  return formats;
}

/// Reads the rows of one sheet.
class _Sheet {
  _Sheet({required this.texts, required this.formats, required this.dayZero});

  final List<String> texts;
  final List<_Format> formats;

  /// Dates are numbers of days since this one.
  final CalendarDate dayZero;

  Future<List<ListRow>> read(Iterable<XmlEvent> events, Pauses pauses) async {
    final rows = <ListRow>[];
    var row = ListRow(0, {});
    var column = -1;
    String? type;
    var format = _Format.number;
    final value = StringBuffer();
    var isInValue = false;
    final text = _Text();

    for (final event in events) {
      text.add(event);
      switch (event) {
        case XmlStartElementEvent(localName: 'row'):
          // Some programs number neither rows nor cells.
          final number = int.tryParse(event['r'] ?? '') ?? row.number + 1;
          row = ListRow(number, {});
          column = -1;
        case XmlStartElementEvent(localName: 'c'):
          column = _column(event['r']) ?? column + 1;
          type = event['t'];
          format =
              formats.elementAtOrNull(int.parse(event['s'] ?? '0')) ??
              _Format.number;
          value.clear();
          text.clear();
        case XmlStartElementEvent(localName: 'v', isSelfClosing: false):
          isInValue = true;
        case XmlTextEvent(value: final part) when isInValue:
          value.write(part);
        case XmlEndElementEvent(localName: 'v'):
          isInValue = false;
        case XmlEndElementEvent(localName: 'c'):
          final cell = type == 'inlineStr'
              ? cellText('$text')
              : _cell('$value', type, format);
          if (cell != null) row.cells[column] = cell;
        case XmlEndElementEvent(localName: 'row'):
          if (row.cells.isNotEmpty) rows.add(row);
          if (pauses.isDue) await pauses.take();
        case XmlEndElementEvent(localName: 'sheetData'):
          return rows;
      }
    }
    return rows;
  }

  Object? _cell(String value, String? type, _Format format) {
    if (value.isEmpty) return null;
    switch (type) {
      case 's':
        return cellText(texts.elementAtOrNull(int.parse(value)) ?? '');
      case 'e': // An error of a formula.
        return null;
      case null || 'n':
        final number = num.tryParse(value);
        if (number == null) return cellText(value);
        if (format.isDate && number >= 1 && number < _daysInExcel) {
          return _date(dayZero.addDays(number.floor()), format);
        }
        return format.digits > 0
            ? textOf(number).padLeft(format.digits, '0')
            : number;
      default:
        return cellText(value);
    }
  }

  /// Excel keeps the first day when only a month or a year was typed. Then the
  /// cell is what it shows, otherwise that day would look like an exact one.
  static Object _date(CalendarDate date, _Format format) {
    if (format.hasDay || date.day != 1) return date;
    final CalendarDate(:year, :month) = date;
    return format.hasMonth || month != 1
        ? '${'$month'.padLeft(2, '0')}.$year'
        : '$year';
  }

  /// Excel has no dates after the year 9999.
  static const _daysInExcel = 2958466;
}

/// 0 for the cell `A7`, 27 for `AB7`.
int? _column(String? place) {
  if (place == null) return null;
  var column = 0;
  for (final char in place.toUpperCase().codeUnits) {
    if (char < 0x41 || char > 0x5A) break;
    column = column * 26 + char - 0x40;
  }
  return column == 0 ? null : column - 1;
}
