import '../../domain/inzh.dart';
import 'tag_camera.dart';

/// The number in the state register that a bar code or a person gives. Null
/// when it is something else.
String? readInzhFrom(String text) {
  final number = withoutSpaces(text).toUpperCase();
  return inzhFromBarcode(number) ?? (inzhParts(number) == null ? null : number);
}

/// Whether [text] was meant to be a whole number of the state register, but has
/// a digit too few or a wrong one. A serial number alone is shorter.
bool isWrongInzh(String text) =>
    _wholeInzh.hasMatch(withoutSpaces(text).toUpperCase()) &&
    readInzhFrom(text) == null;

final _wholeInzh = RegExp(r'^(398[0-9]{7,}|KZ[A-Z].*)$');

/// What the scanner says after a frame.
sealed class Scan {
  const Scan();
}

/// The number of the animal in the state register.
class ScannedTag extends Scan {
  const ScannedTag(this.inzh);

  final String inzh;
}

/// A bar code of something else.
class ScannedOther extends Scan {
  const ScannedOther();
}

/// Decides when a code is read for sure.
///
/// A wrong animal is worse than a slow scanner, and some kinds of codes have no
/// check digit. So a code counts only when it is read twice in a row.
class CodeChecker {
  String? _last;
  bool _isSaid = false;

  /// Gets the codes of a frame. Null when nothing new is certain.
  Scan? add(List<BarCode> codes) {
    final tags = {for (final code in codes) ?readInzhFrom(code.text)};
    // Two animals side by side: it is not known which one is meant.
    if (tags.length > 1) return null;
    final code =
        tags.firstOrNull ??
        codes.where((code) => code.isWhole).firstOrNull?.text;
    if (code == null) return null;
    if (code != _last) {
      _last = code;
      _isSaid = false;
      return null;
    }
    if (_isSaid) return null;
    _isSaid = true;
    return tags.isEmpty ? const ScannedOther() : ScannedTag(code);
  }
}
