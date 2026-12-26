import 'package:app/domain/models/models.dart';
import 'package:app/ui/common/task_card.dart';
import 'package:flutter_test/flutter_test.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';
import 'winter_farm.dart';

/// The same numbers on «Сено» and on «Сегодня», 25 December 2026.
void main() {
  final l10n = texts('ru');

  /// [texts] are on «Сено», [title] and [hint] on the card of «Сегодня».
  Future<void> expectBoth(
    WidgetTester tester, {
    required List<String> texts,
    List<Pattern> without = const [],
    required String title,
    required List<String> hint,
    required TaskTone tone,
  }) async {
    final card = tester.widget<TaskCard>(
      find.ancestor(of: find.text(title), matching: find.byType(TaskCard)),
    );
    expect((card.hint, card.tone), (hint.join('\n'), tone));
    await openTab(tester, l10n.tabHay);
    for (final text in texts) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    for (final text in without) {
      expect(find.textContaining(text), findsNothing, reason: '$text');
    }
  }

  testWidgets('before the winter', (tester) async {
    final farm = await winterFarm(from: '2027-01-10');
    await pumpApp(tester, farm: farm);
    final lasts = l10n.hayLastsUntil('20\u00a0апреля');
    final short = l10n.haySeasonShort('80');
    final starts = l10n.haySeasonStarts('10\u00a0января');
    await expectBoth(
      tester,
      texts: [lasts, l10n.hayLeft('100'), starts, short, l10n.hayNeed('180')],
      title: lasts,
      hint: [short, starts],
      tone: TaskTone.warning,
    );
  });

  testWidgets('before the winter without a stock', (tester) async {
    final farm = await winterFarm(from: '2027-01-10', stock: null);
    await pumpApp(tester, farm: farm);
    final starts = l10n.haySeasonStarts('10\u00a0января');
    await expectBoth(
      tester,
      texts: [l10n.todayHayNoStock, starts],
      without: ['Осталось', 'До конца зимовки'],
      title: l10n.todayHayNoStock,
      // Not what they eat now: they do not yet.
      hint: [starts],
      tone: TaskTone.warning,
    );
  });

  testWidgets('in the middle of the winter', (tester) async {
    await pumpApp(tester, farm: await winterFarm());
    final lasts = l10n.hayLastsUntil('11\u00a0марта');
    final short = l10n.haySeasonShort('50');
    await expectBoth(
      tester,
      texts: [
        lasts,
        l10n.hayLeft('76'),
        short,
        l10n.hayNeed('126'),
        l10n.hayStockOn('1\u00a0декабря'),
      ],
      without: ['Расход начнётся', 'С добавкой'],
      title: lasts,
      hint: [short],
      tone: TaskTone.warning,
    );
  });

  testWidgets('the next day a day less is left', (tester) async {
    await pumpApp(tester, farm: await winterFarm());
    await tester.pump(const Duration(days: 1));
    await tester.pump();
    final short = l10n.haySeasonShort('50');
    await expectBoth(
      tester,
      texts: [l10n.hayLeft('75'), short, l10n.hayNeed('125')],
      title: l10n.hayLastsUntil('11\u00a0марта'),
      hint: [short],
      tone: TaskTone.warning,
    );
  });

  testWidgets('when there is enough', (tester) async {
    await pumpApp(tester, farm: await winterFarm(stock: 200));
    final lasts = l10n.hayLastsUntil('19\u00a0июня');
    final spare = l10n.haySeasonSpare('50');
    await expectBoth(
      tester,
      texts: [lasts, l10n.hayLeft('176'), spare],
      title: lasts,
      hint: [spare],
      tone: TaskTone.normal,
    );
  });

  testWidgets('a day almost a year ahead has its year', (tester) async {
    final farm = await winterFarm(from: '2027-11-10');
    await pumpApp(tester, farm: farm);
    final starts = l10n.haySeasonStarts('10\u00a0ноября\u00a02027\u202fг.');
    await openTab(tester, l10n.tabHay);
    expect(find.text(starts), findsOneWidget);
  });

  testWidgets('a day after more than a year has its year', (tester) async {
    await pumpApp(tester, farm: await winterFarm(stock: 1000));
    final lasts = l10n.hayLastsUntil('27\u00a0августа\u00a02029\u202fг.');
    await expectBoth(
      tester,
      texts: [lasts],
      title: lasts,
      hint: [l10n.haySeasonSpare('850')],
      tone: TaskTone.normal,
    );
  });

  testWidgets('after the winter only what is left', (tester) async {
    final farm = await winterFarm(from: '2026-06-01', stockOn: '2026-11-01');
    await pumpApp(tester, farm: farm);
    final over = l10n.haySeasonOver('73');
    await expectBoth(
      tester,
      texts: [over],
      without: ['Нужно на', 'Расход в день', 'хватит', 'Запас вписан'],
      title: l10n.tabHay,
      hint: [over],
      tone: TaskTone.quiet,
    );
  });

  testWidgets('after the winter without a stock', (tester) async {
    final farm = await winterFarm(from: '2026-06-01', stock: null);
    await pumpApp(tester, farm: farm);
    await expectBoth(
      tester,
      texts: [l10n.todayHayNoStock],
      without: ['осталось', 'Нужно на', 'Расход в день'],
      title: l10n.tabHay,
      hint: [l10n.todayHayNoStock],
      tone: TaskTone.quiet,
    );
  });

  testWidgets('when the hay has run out', (tester) async {
    await pumpApp(tester, farm: await winterFarm(stock: 20));
    final short = l10n.haySeasonShort('126');
    await expectBoth(
      tester,
      texts: [l10n.hayRunOut, short],
      without: ['Осталось', 'Сена хватит'],
      title: l10n.hayRunOut,
      hint: [short],
      tone: TaskTone.warning,
    );
  });

  testWidgets('when the hay has run out and nobody eats it', (tester) async {
    final farm = await winterFarm(stock: 0);
    await farm.hay.setNorm(AnimalGroup.cow, 0);
    await pumpApp(tester, farm: farm);
    await expectBoth(
      tester,
      texts: [l10n.hayRunOut],
      without: ['Осталось', 'До конца зимовки'],
      title: l10n.hayRunOut,
      hint: [l10n.todayHayDaily('0')],
      tone: TaskTone.normal,
    );
  });

  testWidgets('less than half a bale', (tester) async {
    await pumpApp(tester, farm: await winterFarm(stock: 24.1, baleKg: 400));
    final lasts = l10n.hayLastsUntil('25\u00a0декабря');
    await expectBoth(
      tester,
      texts: [lasts, l10n.hayLeft('0,1')],
      title: lasts,
      hint: [l10n.haySeasonShort('126')],
      tone: TaskTone.warning,
    );
  });

  testWidgets('a stock in bales', (tester) async {
    await pumpApp(tester, farm: await winterFarm(baleKg: 400));
    final lasts = l10n.hayLastsUntil('11\u00a0марта');
    await expectBoth(
      tester,
      texts: [lasts, l10n.hayLeftBales('76', 190)],
      title: lasts,
      hint: [l10n.haySeasonShort('50')],
      tone: TaskTone.warning,
    );
  });

  testWidgets('with the addition for frost', (tester) async {
    final farm = await winterFarm();
    await farm.hay.setFrostPercent(20);
    await pumpApp(tester, farm: farm);
    final lasts = l10n.hayLastsUntil('26\u00a0февраля');
    final short = l10n.haySeasonShort('75');
    final frost = l10n.hayFrostOn('20');
    await expectBoth(
      tester,
      texts: [lasts, l10n.hayLeft('76'), short, frost],
      title: lasts,
      hint: [short, frost],
      tone: TaskTone.warning,
    );
  });

  testWidgets('sold animals ate until they were sold', (tester) async {
    final farm = await winterFarm();
    for (final animal in await farm.herd) {
      if (int.parse(animal.tag) < 50) {
        await farm.animals.leave(
          animal.id,
          date: day('2026-12-15'),
          reason: LeftReason.sold,
        );
      }
    }
    await pumpApp(tester, farm: farm);
    // 24 days of 50 cows and 14 days of the other 50.
    final lasts = l10n.hayLastsUntil('5\u00a0июня');
    final spare = l10n.haySeasonSpare('18');
    await expectBoth(
      tester,
      texts: [lasts, l10n.hayLeft('81'), spare],
      title: lasts,
      hint: [spare],
      tone: TaskTone.normal,
    );
  });
}
