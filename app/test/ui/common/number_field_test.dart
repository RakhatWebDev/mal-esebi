import 'package:app/ui/common/number_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';

void main() {
  Future<(TextEditingController, List<double?>)> pump(
    WidgetTester tester, {
    int decimals = 1,
    String text = '',
  }) async {
    final controller = TextEditingController(text: text);
    addTearDown(controller.dispose);
    final changes = <double?>[];
    await pumpWidgetInApp(
      tester,
      NumberField(
        label: 'Вес, кг',
        controller: controller,
        decimals: decimals,
        onChanged: changes.add,
      ),
    );
    return (controller, changes);
  }

  for (final (decimals, typed, shown, value) in [
    (1, '412', '412', 412.0),
    (1, '412,5', '412,5', 412.5),
    (1, '412.5', '412,5', 412.5),
    (1, '412,54', '412,5', 412.5),
    (2, '0,654', '0,65', 0.65),
    (1, '4a1-2', '412', 412.0),
    (1, '1,2,3', '1,2', 1.2),
    (1, '1 000,5', '1000,5', 1000.5),
    (0, '120', '120', 120.0),
    (0, '12,5', '12', 12.0),
  ]) {
    testWidgets('$decimals decimals: "$typed" becomes "$shown"', (
      tester,
    ) async {
      final (controller, changes) = await pump(tester, decimals: decimals);
      await tester.enterText(find.byType(TextField), typed);
      expect(controller.text, shown);
      expect(changes, [value]);
    });
  }

  testWidgets('a cleared field has no value', (tester) async {
    final (_, changes) = await pump(tester, text: '412');
    await tester.enterText(find.byType(TextField), '');
    expect(changes, [null]);
  });

  testWidgets('a wrong character does not move the cursor', (tester) async {
    final (controller, _) = await pump(tester, text: '412');
    await tester.showKeyboard(find.byType(TextField));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '4x12',
        selection: TextSelection.collapsed(offset: 2),
      ),
    );
    await tester.pump();
    expect(controller.text, '412');
    expect(controller.selection.baseOffset, 1);
  });

  testWidgets('the keyboard has a comma only when it is needed', (
    tester,
  ) async {
    await pump(tester);
    expect(
      tester.widget<TextField>(find.byType(TextField)).keyboardType,
      const TextInputType.numberWithOptions(decimal: true),
    );
    await pump(tester, decimals: 0);
    expect(
      tester.widget<TextField>(find.byType(TextField)).keyboardType,
      TextInputType.number,
    );
  });
}
