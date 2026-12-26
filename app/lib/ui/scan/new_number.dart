import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/inzh.dart';

/// A number that is not in the herd, on its way from the scanner to the form
/// for a new animal.
final newNumberProvider = NotifierProvider<NewNumber, String?>(NewNumber.new);

class NewNumber extends Notifier<String?> {
  @override
  String? build() => null;

  void send(String number) => state = number;

  /// Gives the number only once.
  String? take() {
    final number = state;
    state = null;
    return number;
  }
}

/// Puts the numbers from the scanner into the fields of a form.
///
/// The next number is of another tag, so what was scanned before goes away. What
/// a person has typed into the fields stays.
class NumberFields {
  NumberFields({required this.tag, required this.inzh});

  final TextEditingController tag;
  final TextEditingController inzh;

  String? _scannedTag;
  String? _scannedInzh;

  /// The tag has only the end of the number in the state register printed large,
  /// so that goes into the field for the tag.
  void fill(String number) {
    clear();
    final serial = inzhParts(number)?.serial;
    // Typed in the scanner.
    if (serial == null) {
      tag.text = number;
      return;
    }
    if (tag.text.isEmpty) tag.text = _scannedTag = serial;
    inzh.text = _scannedInzh = number;
  }

  /// Takes out what was scanned.
  void clear() {
    if (tag.text == _scannedTag) tag.clear();
    if (inzh.text == _scannedInzh) inzh.clear();
    _scannedTag = _scannedInzh = null;
  }
}
