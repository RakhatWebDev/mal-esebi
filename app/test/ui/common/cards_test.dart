import 'package:app/domain/models/models.dart';
import 'package:app/ui/common/animal_avatar.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/common/task_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';

void main() {
  group('AnimalRow', () {
    Widget row({bool isExample = false, VoidCallback? onTap}) => AnimalRow(
      id: 'a',
      species: Species.sheep,
      tag: '0412',
      group: 'Овца',
      details: '5 лет 2 мес · 71 кг',
      isExample: isExample,
      onTap: onTap ?? () {},
    );

    testWidgets('shows the tag, the group and the details', (tester) async {
      await pumpWidgetInApp(tester, row());
      expect(find.text('№ 0412 · Овца'), findsOneWidget);
      expect(find.text('5 лет 2 мес · 71 кг'), findsOneWidget);
      expect(find.text('пример'), findsNothing);
      final avatar = tester.widget<AnimalAvatar>(find.byType(AnimalAvatar));
      expect((avatar.id, avatar.species), ('a', Species.sheep));
    });

    testWidgets('marks an example', (tester) async {
      await pumpWidgetInApp(tester, row(isExample: true));
      expect(find.text('пример'), findsOneWidget);
    });

    testWidgets('opens the animal from any place in the row', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(tester, row(onTap: () => taps++));
      final area = tester.getRect(find.byType(AnimalRow));
      await tester.tapAt(area.centerLeft + const Offset(4, 0));
      await tester.tapAt(area.centerRight - const Offset(4, 0));
      expect(taps, 2);
    });
  });

  group('TaskCard', () {
    testWidgets('shows what to do and does it', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        TaskCard(
          title: 'Пора взвесить: 7',
          hint: 'Не взвешивали больше 30 дней',
          action: 'Открыть список',
          onTap: () => taps++,
        ),
      );
      expect(find.text('Пора взвесить: 7'), findsOneWidget);
      expect(find.text('Не взвешивали больше 30 дней'), findsOneWidget);
      await tester.tap(find.text('Открыть список'));
      await tester.tapAt(tester.getTopLeft(find.byType(TaskCard)) + _inside);
      expect(taps, 2);
    });

    testWidgets('without an action only informs', (tester) async {
      await pumpWidgetInApp(
        tester,
        const TaskCard(title: 'Ждут отправки: 3', hint: 'Отправятся сами'),
      );
      expect(find.byType(InkWell), findsNothing);
    });
  });
}

const _inside = Offset(8, 8);
