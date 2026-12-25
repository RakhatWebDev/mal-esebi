import 'package:app/ui/common/labeled_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Types into the field with the given label.
Future<void> fill(WidgetTester tester, String label, String text) async {
  final field = find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(LabeledField),
    ),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

/// Presses the button with the given text or tooltip, scrolling to it.
///
/// [within] is the card, when several have such a button.
Future<void> press(WidgetTester tester, String label, {Type? within}) async {
  final named = find.byTooltip(label);
  final button = named.evaluate().isNotEmpty
      ? named
      : find.ancestor(
          of: within == null
              ? find.text(label)
              : find.descendant(
                  of: find.byType(within),
                  matching: find.text(label),
                ),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// What [stream] holds now. A plain `await stream.first` never returns in a
/// widget test, where time stands still.
Future<T> now<T>(WidgetTester tester, Stream<T> stream) async =>
    (await tester.runAsync(() => stream.first)) as T;
