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

/// Puts a scanned or typed [number] into the fields of a form.
///
/// The tag has only the end of the number in the state register printed large.
/// So that goes into the field for the tag, unless a person has typed something
/// else there. [inzh] is null in a form without that field.
///
/// What was scanned before goes away: it was another tag.
void fillNumber(
  String number, {
  required TextEditingController tag,
  required TextEditingController? inzh,
}) {
  final serial = inzhParts(number)?.serial;
  final isScanned = tag.text == inzhParts(inzh?.text ?? '')?.serial;
  if (serial == null) {
    tag.text = number;
    if (isScanned) inzh?.clear();
    return;
  }
  if (inzh == null || tag.text.isEmpty || isScanned) tag.text = serial;
  inzh?.text = number;
}
