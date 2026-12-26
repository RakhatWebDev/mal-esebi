import 'package:material_ui/material_ui.dart';

import '../../data/repositories/animal_repository.dart';
import '../../domain/inzh.dart';
import '../../l10n/app_localizations.dart';
import '../common/labeled_field.dart';

/// Not a ready text: the language can be changed while the error is shown.
typedef FieldError = String Function(AppLocalizations l10n);

/// The number in the state animal register.
class InzhField extends StatelessWidget {
  const InzhField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.error,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String? error;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LabeledField(
      label: l10n.fieldInzh,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        cursorOpacityAnimates: false,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.characters,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          hintText: l10n.fieldInzhHint,
          errorText: error,
        ),
        onChanged: (_) => onChanged(),
      ),
    );
  }
}

/// The number as it is saved. Null when nothing is typed.
String? readInzh(TextEditingController field) {
  final number = withoutSpaces(field.text).toUpperCase();
  return number.isEmpty ? null : number;
}

/// Why [inzh] cannot be the number of the animal [id], null when it can.
///
/// [animals] are those in the herd and those that left it: the number is given
/// once and for the whole life.
FieldError? inzhError(
  String? inzh, {
  String? id,
  required Iterable<HerdEntry> animals,
}) {
  if (inzh == null) return null;
  if (inzhParts(inzh) == null) return (l10n) => l10n.errorInzh;
  for (final animal in animals) {
    if (animal.inzh == inzh && animal.id != id) {
      return (l10n) => l10n.errorInzhTaken(animal.tag);
    }
  }
  return null;
}
