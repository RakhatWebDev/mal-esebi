import 'package:app/ui/common/confirm_dialog.dart';
import 'package:app/ui/common/toast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';

void main() {
  group('confirm', () {
    Future<List<bool>> ask(WidgetTester tester) async {
      final answers = <bool>[];
      await pumpWidgetInApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => answers.add(
              await confirm(
                context,
                question: 'Точно удалить?',
                action: 'Удалить животное',
              ),
            ),
            child: const Text('Открыть'),
          ),
        ),
      );
      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();
      expect(find.text('Точно удалить?'), findsOneWidget);
      return answers;
    }

    testWidgets('the action button means yes', (tester) async {
      final answers = await ask(tester);
      await tester.tap(find.text('Удалить животное'));
      await tester.pumpAndSettle();
      expect(answers, [true]);
      expect(find.text('Точно удалить?'), findsNothing);
    });

    testWidgets('the cancel button means no', (tester) async {
      final answers = await ask(tester);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(answers, [false]);
    });

    testWidgets('closing it in any other way means no', (tester) async {
      final answers = await ask(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(answers, [false]);
    });
  });

  group('showToast', () {
    Future<void> pump(WidgetTester tester) => pumpWidgetInApp(
      tester,
      Builder(
        builder: (context) => Column(
          children: [
            for (final text in ['№ 0412 добавлено', 'Удалено'])
              TextButton(
                onPressed: () => showToast(context, text),
                child: Text('Показать $text'),
              ),
          ],
        ),
      ),
    );

    testWidgets('disappears by itself', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Показать Удалено'));
      await tester.pumpAndSettle();
      expect(find.text('Удалено'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Удалено'), findsNothing);
    });

    testWidgets('a new message replaces the old one at once', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Показать № 0412 добавлено'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Показать Удалено'));
      await tester.pumpAndSettle();
      expect(find.text('№ 0412 добавлено'), findsNothing);
      expect(find.text('Удалено'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });
  });
}
