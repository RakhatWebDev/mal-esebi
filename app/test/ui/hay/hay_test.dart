import 'dart:convert';
import 'dart:io';

import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/hay_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/date_field.dart';
import 'package:app/ui/hay/hay_result.dart';
import 'package:app/ui/shell/app_bottom_bar.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';
import 'winter_farm.dart';

/// A phone that cannot save anything about hay.
class _FullPhone extends FakeFarm {
  _FullPhone() : super(now: () => noon);

  late final _full = _FullHay(super.hay);

  @override
  HayRepository get hay => _full;
}

class _FullHay implements HayRepository {
  _FullHay(this._saved);

  final HayRepository _saved;

  @override
  Stream<HayConfig> watch() => _saved.watch();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('Disk full');
}

void main() {
  final l10n = texts('ru');
  final today = CalendarDate.onFarm(noon);

  final days = l10n.fieldDaysOnHay;
  final stock = l10n.fieldStock;
  final bales = l10n.fieldBales;
  final baleKg = l10n.fieldBaleKg;
  final tonnes = l10n.hayStockUnit('tonnes');
  String norm(AnimalGroup group) => l10n.groupPlural(group.code);

  Future<void> leaveField(WidgetTester tester) async {
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
  }

  Future<FakeFarm> pumpHay(WidgetTester tester, {FakeFarm? farm}) async {
    // Tall, so that the result is on the screen together with the fields.
    final data = await pumpApp(
      tester,
      farm: farm ?? await sampleFarm(),
      size: const Size(393, 1800),
    );
    await openTab(tester, l10n.tabHay);
    return data;
  }

  /// The line of the result that starts with [label].
  Finder result(String label, String value) => find.descendant(
    of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
    matching: find.text(value),
  );

  Future<void> pressSave(WidgetTester tester) => pressText(tester, l10n.save);

  Future<HayConfig> saved(FakeFarm farm) => now(farm.hay.watch());

  Future<void> addHeads(FakeFarm farm, AnimalGroup group, int count) async {
    final (sex, born) = switch (group) {
      AnimalGroup.cow => (Sex.female, '2020-01-01'),
      AnimalGroup.bull => (Sex.male, '2020-01-01'),
      AnimalGroup.heifer => (Sex.female, '2025-06-01'),
      AnimalGroup.steer => (Sex.male, '2025-06-01'),
      AnimalGroup.calf => (Sex.female, '2026-06-01'),
      AnimalGroup.sheep => (Sex.female, null),
    };
    for (var i = 0; i < count; i++) {
      await farm.addAnimal(
        '${group.code}-$i',
        species: group == AnimalGroup.sheep ? Species.sheep : Species.cattle,
        sex: sex,
        born: born,
      );
    }
  }

  // The same examples as for `hayPlan`, made by the prototype.
  final examples =
      (json.decode(
            File('test/domain/prototype/examples.json').readAsStringSync(),
          ) as Map)['hay']
          as List;
  for (final (i, (daily, need, lasts, total)) in [
    ('0,37\u00a0т', '66\u00a0т', '162', l10n.hayShort('6,4')),
    ('0,11\u00a0т', '22\u00a0т', '357', l10n.hayEnough('18')),
    ('0,05\u00a0т', '4,5\u00a0т', '100', l10n.hayEnough('0,5')),
  ].indexed) {
    testWidgets('typed numbers give the result of example ${i + 1}', (
      tester,
    ) async {
      final example = examples[i] as Map;
      final farm = FakeFarm(now: () => noon);
      for (final group in AnimalGroup.values) {
        await addHeads(
          farm,
          group,
          (example['heads'] as Map)[group.code] as int,
        );
      }
      await pumpHay(tester, farm: farm);
      await type(tester, days, '${example['days']}');
      await type(tester, stock, '${example['stock']}');
      await pressSave(tester);
      for (final group in AnimalGroup.values) {
        await type(
          tester,
          norm(group),
          '${(example['norms'] as Map)[group.code]}',
        );
      }
      expect(result(l10n.hayDaily, daily), findsOneWidget);
      expect(result(l10n.hayNeed('${example['days']}'), need), findsOneWidget);
      expect(find.text(l10n.todayHayLasts(lasts)), findsOneWidget);
      expect(find.text(total), findsOneWidget);
    });
  }

  testWidgets('a group has its heads and tonnes a day', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await addHeads(farm, AnimalGroup.cow, 20);
    await pumpHay(tester, farm: farm);
    expect(find.text('${l10n.hayHeads}: 20'), findsOneWidget);
    expect(find.text('${l10n.hayPerDay}: 0,2'), findsOneWidget);
    expect(find.text('${l10n.hayHeads}: 0'), findsNWidgets(5));
    expect(fieldText(tester, norm(AnimalGroup.sheep)), '1,5');
  });

  testWidgets('the hay of one calf is not rounded to nothing', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await addHeads(farm, AnimalGroup.calf, 1);
    await pumpHay(tester, farm: farm);
    expect(find.text('${l10n.hayPerDay}: 0,003'), findsOneWidget);
  });

  testWidgets('a few kilograms short are not rounded to nothing', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    await addHeads(farm, AnimalGroup.calf, 1);
    await farm.hay.setStock(0.1);
    await farm.hay.setDaysOnHay(34);
    await pumpHay(tester, farm: farm);
    expect(find.text(l10n.hayShort('0,002')), findsOneWidget);
  });

  testWidgets('the answer is seen without scrolling', (tester) async {
    await pumpApp(tester, farm: await sampleFarm());
    await openTab(tester, l10n.tabHay);
    expect(
      tester.getRect(find.text(l10n.hayShort('12'))).bottom,
      lessThan(tester.getRect(find.byType(AppBottomBar)).top),
    );
  });

  testWidgets('a norm is saved at once', (tester) async {
    final farm = await pumpHay(tester);
    await type(tester, norm(AnimalGroup.cow), '12,5');
    expect((await saved(farm)).norms.of(AnimalGroup.cow, today), 12.5);
  });

  testWidgets('a norm that is deleted digit by digit stays saved', (
    tester,
  ) async {
    final farm = await pumpHay(tester);
    for (final text in ['1', '']) {
      await type(tester, norm(AnimalGroup.cow), text);
    }
    expect(fieldText(tester, norm(AnimalGroup.cow)), '');
    await leaveField(tester);
    expect(fieldText(tester, norm(AnimalGroup.cow)), '10');
    expect((await saved(farm)).norms.of(AnimalGroup.cow, today), 10);
  });

  testWidgets('a number that was not saved is not lost in silence', (
    tester,
  ) async {
    await pumpHay(tester, farm: _FullPhone());
    await type(tester, norm(AnimalGroup.cow), '5');
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.errorUnknown), findsOneWidget);
  });

  testWidgets('a change from another phone does not disturb typing', (
    tester,
  ) async {
    final farm = await pumpHay(tester);
    await type(tester, norm(AnimalGroup.cow), '11,');
    await farm.hay.setNorm(AnimalGroup.cow, 9);
    await farm.hay.setNorm(AnimalGroup.bull, 15);
    await tester.pumpAndSettle();
    expect(fieldText(tester, norm(AnimalGroup.cow)), '11,');
    expect(fieldText(tester, norm(AnimalGroup.bull)), '15');
    await leaveField(tester);
    expect(fieldText(tester, norm(AnimalGroup.cow)), '9');
  });

  testWidgets('a stock that was not entered is an empty field', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('1');
    await pumpHay(tester, farm: farm);
    expect(fieldText(tester, stock), '');
    expect(find.text(l10n.todayHayNoStock), findsOneWidget);
    expect(find.textContaining('Не хватает'), findsNothing);
    expect(find.textContaining('Осталось'), findsNothing);
  });

  testWidgets('without animals there is nothing to compare', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.hay.setStock(10);
    await pumpHay(tester, farm: farm);
    expect(result(l10n.hayDaily, '0\u00a0т'), findsOneWidget);
    expect(find.text(l10n.hayLeft('10')), findsOneWidget);
    expect(find.textContaining('хват'), findsNothing);
  });

  group('the button', () {
    testWidgets('saves the stock, and typing does not', (tester) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      expect(fieldText(tester, stock), '76');
      await type(tester, stock, '150,5');
      expect((await saved(farm)).stockT, 100);
      expect(find.text(l10n.hayLeft('76')), findsOneWidget);
      await pressSave(tester);
      final hay = await saved(farm);
      expect((hay.stockT, hay.stockDate), (150.5, today));
      expect(find.text(l10n.doneSaved), findsOneWidget);
      expect(find.text(l10n.hayLeft('151')), findsOneWidget);
      expect(find.text(l10n.hayStockOn('25\u00a0декабря')), findsOneWidget);
      expect(fieldText(tester, stock), '150,5');
    });

    testWidgets('does not bring the eaten hay back', (tester) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      final before = await saved(farm);
      await pressSave(tester);
      await type(tester, stock, '7');
      await type(tester, stock, '');
      await pressSave(tester);
      expect(await saved(farm), before);
      expect(fieldText(tester, stock), '76');
    });

    testWidgets('saves what was typed as it is, 0 too', (tester) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      await type(tester, stock, '0');
      await pressSave(tester);
      expect((await saved(farm)).stockDate, today);
      expect(find.text(l10n.hayRunOut), findsOneWidget);
    });

    testWidgets('saves the whole number of days, not its first digit', (
      tester,
    ) async {
      final farm = await winterFarm(from: '2026-12-01');
      await pumpHay(tester, farm: farm);
      await type(tester, days, '4');
      await type(tester, days, '40');
      expect(result(l10n.hayNeed('156'), '156\u00a0т'), findsOneWidget);
      await pressSave(tester);
      final hay = await saved(farm);
      expect(hay.winters, {day('2026-12-01'): 40});
      expect((hay.stockT, hay.stockDate), (100, day('2026-12-01')));
      expect(result(l10n.hayNeed('16'), '16\u00a0т'), findsOneWidget);
    });

    testWidgets('saves more days than in a year as a year', (tester) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      // The second time there is nothing new to save.
      for (var i = 0; i < 2; i++) {
        await type(tester, days, '900');
        await pressSave(tester);
        expect((await saved(farm)).daysOnHay, 366);
        expect(fieldText(tester, days), '366');
      }
    });

    testWidgets('saves nothing when the phone is full', (tester) async {
      await pumpHay(tester, farm: _FullPhone());
      await type(tester, stock, '5');
      await pressSave(tester);
      expect(tester.takeException(), isStateError);
      expect(find.text(l10n.errorUnknown), findsOneWidget);
      expect(find.text(l10n.doneSaved), findsNothing);
      expect(fieldText(tester, stock), '5');
    });

    testWidgets('waits while another phone changes the same', (tester) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      await type(tester, stock, '40,');
      await farm.hay.setStock(77);
      await farm.hay.setDaysOnHay(150);
      await farm.hay.setFeedingFrom(day('2026-11-10'));
      await farm.hay.setBaleKg(350);
      await tester.pumpAndSettle();
      expect(fieldText(tester, days), '150');
      expect(find.text('10.11.2026'), findsOneWidget);
      // Not in bales, or the typed number would be lost.
      expect(fieldText(tester, stock), '40,');
      await pressSave(tester);
      final hay = await saved(farm);
      expect((hay.stockT, hay.stockDate, hay.baleKg), (40, today, 350));
      expect(find.text(l10n.hayLeftBales('40', 114)), findsOneWidget);
    });

    testWidgets('keeps typed bales when another phone chooses tonnes', (
      tester,
    ) async {
      final farm = await winterFarm(baleKg: 400);
      await pumpHay(tester, farm: farm);
      await type(tester, bales, '250');
      await farm.hay.setBaleKg(null);
      await tester.pumpAndSettle();
      expect(fieldText(tester, bales), '250');
      await pressSave(tester);
      expect(find.text(l10n.errorBaleKg), findsOneWidget);
      await type(tester, baleKg, '400');
      await pressSave(tester);
      final hay = await saved(farm);
      expect((hay.stockT, hay.stockDate, hay.baleKg), (100, today, 400));
    });

    testWidgets('shows bales as soon as another phone counts in them', (
      tester,
    ) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      await type(tester, days, '150');
      await farm.hay.setBaleKg(400);
      await tester.pumpAndSettle();
      expect(fieldText(tester, bales), '190');
      expect(fieldText(tester, baleKg), '400');
    });

    testWidgets('takes no days on hay for an empty field', (tester) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      final before = await saved(farm);
      await type(tester, days, '0');
      await pressSave(tester);
      expect(await saved(farm), before);
      expect(fieldText(tester, days), '180');
    });

    testWidgets('does not save what was typed the day before', (tester) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      await type(tester, stock, '40');
      await tester.pump(const Duration(days: 1));
      await tester.pumpAndSettle();
      expect(fieldText(tester, stock), '75');
      final before = await saved(farm);
      await pressSave(tester);
      expect(await saved(farm), before);
    });
  });

  group('on an iPhone, where the number keyboard has no key to save,', () {
    // The page in Safari, and what is left of it over the keyboard.
    const page = Size(402, 714);
    const left = 404.0;

    Future<void> openField(
      WidgetTester tester,
      String name, {
      int? baleKg,
      double textScale = 1,
    }) async {
      await pumpApp(
        tester,
        farm: await winterFarm(baleKg: baleKg),
        size: page,
        textScale: textScale,
      );
      await openTab(tester, l10n.tabHay);
      await tester.showKeyboard(field(name));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(
        bottom: (page.height - left) * 2,
      );
      await tester.pumpAndSettle();
    }

    Rect button(WidgetTester tester) =>
        tester.getRect(find.widgetWithText(FilledButton, l10n.save));

    for (final (name, kg) in [
      (stock, null),
      (bales, 400),
      (baleKg, 400),
      (days, null),
    ]) {
      testWidgets('the button is seen under «$name»', (tester) async {
        await openField(tester, name, baleKg: kg);
        expect(tester.getRect(field(name)).top, greaterThanOrEqualTo(0));
        // Not so close to the digits that a thumb in a glove hits them.
        expect(button(tester).bottom, lessThan(left - 8));
      });
    }

    testWidgets('the typed number is seen when there is no room for both', (
      tester,
    ) async {
      await openField(tester, bales, baleKg: 400, textScale: 2);
      tester.testTextInput.enterText('7');
      await tester.pumpAndSettle();
      final typed = tester.getRect(field(bales));
      expect(typed.top, greaterThanOrEqualTo(0));
      expect(typed.bottom, lessThanOrEqualTo(left));
      expect(button(tester).bottom, greaterThan(left));
    });

    testWidgets('the button gives the answer', (tester) async {
      await openField(tester, stock);
      tester.testTextInput.enterText('150');
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.save));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(find.text(l10n.hayLeft('150')), findsOneWidget);
      expect(
        tester.getRect(find.byType(HayResult)).top,
        greaterThanOrEqualTo(0),
      );
    });
  });

  group('the first day on hay', () {
    DateField dayField(WidgetTester tester) =>
        tester.widget(find.byType(DateField));

    testWidgets('is chosen in the calendar, also a day ahead', (tester) async {
      final farm = await winterFarm(from: null);
      await pumpHay(tester, farm: farm);
      expect(find.text(l10n.todayHayLasts('100')), findsOneWidget);
      await press(tester, find.byIcon(Icons.calendar_today_outlined));
      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.firstDate, DateTime(2025, 12, 25));
      expect(picker.lastDate, DateTime(2027, 12, 25));
      await tester.tap(find.text('31'));
      await tester.tap(find.text('ОК'));
      await tester.pumpAndSettle();
      expect(find.text('31.12.2026'), findsOneWidget);
      expect((await saved(farm)).winters, isEmpty);
      await pressSave(tester);
      expect((await saved(farm)).winters, {day('2026-12-31'): 180});
      expect(
        find.text(l10n.haySeasonStarts('31\u00a0декабря')),
        findsOneWidget,
      );
    });

    testWidgets('and the days are for the new winter, not for this one', (
      tester,
    ) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      dayField(tester).onChanged(day('2027-11-10'));
      await type(tester, days, '30');
      await pressSave(tester);
      final hay = await saved(farm);
      expect(hay.winters, {day('2026-11-01'): 54, day('2027-11-10'): 30});
      expect(hay.daysOnHay, 30);
      expect(find.text(l10n.hayLeft('76')), findsOneWidget);
    });

    testWidgets('is corrected together with the days', (tester) async {
      final farm = await winterFarm(stockOn: '2026-10-20');
      await pumpHay(tester, farm: farm);
      expect(find.text(l10n.hayLeft('46')), findsOneWidget);
      dayField(tester).onChanged(day('2026-12-01'));
      await type(tester, days, '20');
      await pressSave(tester);
      final hay = await saved(farm);
      expect(hay.winters, {day('2026-11-01'): 0, day('2026-12-01'): 20});
      // The hay of the 20 days is eaten once.
      expect(find.text(l10n.haySeasonOver('80')), findsOneWidget);
    });

    testWidgets('that is the same leaves only the days to save', (
      tester,
    ) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      dayField(tester).onChanged(day('2026-11-01'));
      await type(tester, days, '150');
      await pressSave(tester);
      final hay = await saved(farm);
      expect(hay.winters, {day('2026-11-01'): 150});
      expect(hay.daysOnHay, 150);
    });

    testWidgets('stays as chosen while another phone changes something', (
      tester,
    ) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      dayField(tester).onChanged(day('2026-11-20'));
      await farm.hay.setFrostPercent(10);
      await tester.pumpAndSettle();
      expect(find.text('20.11.2026'), findsOneWidget);
      await pressSave(tester);
      expect((await saved(farm)).winters, {
        day('2026-11-01'): 0,
        day('2026-11-20'): 180,
      });
    });

    testWidgets('without it the days are not of the winter that is over', (
      tester,
    ) async {
      final farm = await winterFarm(from: '2026-06-01', stockOn: '2026-11-01');
      await pumpHay(tester, farm: farm);
      await type(tester, days, '150');
      await pressSave(tester);
      final hay = await saved(farm);
      expect(hay.winters, {day('2026-06-01'): 180});
      expect(hay.daysOnHay, 150);
      expect(find.text(l10n.haySeasonOver('73')), findsOneWidget);
    });

    testWidgets('of a winter that is over leaves the field once saved', (
      tester,
    ) async {
      final farm = await winterFarm(from: '2026-06-01', stockOn: '2026-11-01');
      await pumpHay(tester, farm: farm);
      final before = await saved(farm);
      dayField(tester).onChanged(day('2026-06-01'));
      await tester.pumpAndSettle();
      await pressSave(tester);
      expect(await saved(farm), before);
      // Or the days that are typed next would seem to be of this winter.
      expect(dayField(tester).date, isNull);
    });

    testWidgets('can be chosen in a calendar that was opened yesterday', (
      tester,
    ) async {
      final farm = await winterFarm(from: null);
      await pumpHay(tester, farm: farm);
      await press(tester, find.byIcon(Icons.calendar_today_outlined));
      await tester.pump(const Duration(days: 1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('31'));
      await tester.tap(find.text('ОК'));
      await tester.pumpAndSettle();
      await pressSave(tester);
      expect((await saved(farm)).winters, {day('2026-12-31'): 180});
    });

    testWidgets('and the days can be of a winter that is over', (tester) async {
      final farm = await winterFarm(from: null);
      await pumpHay(tester, farm: farm);
      dayField(tester).onChanged(day('2026-02-01'));
      await type(tester, days, '100');
      await pressSave(tester);
      expect((await saved(farm)).winters, {day('2026-02-01'): 100});
      expect(find.text(l10n.haySeasonOver('100')), findsOneWidget);
      // The field waits for the next winter.
      expect(dayField(tester).date, isNull);
    });
  });

  group('bales', () {
    testWidgets('need the weight of one, and it is asked once', (tester) async {
      final farm = await winterFarm(stock: 0);
      await pumpHay(tester, farm: farm);
      final before = await saved(farm);
      await pressText(tester, l10n.hayStockUnit('bales'));
      await type(tester, bales, '250');
      for (final wrong in ['', '0', '2001']) {
        await type(tester, baleKg, wrong);
        await pressSave(tester);
        expect(find.text(l10n.errorBaleKg), findsOneWidget, reason: wrong);
        expect(await saved(farm), before, reason: wrong);
      }
      await type(tester, baleKg, '400');
      expect(find.text(l10n.errorBaleKg), findsNothing);
      await pressSave(tester);
      final hay = await saved(farm);
      expect((hay.stockT, hay.stockDate, hay.baleKg), (100, today, 400));
      expect(find.text(l10n.hayLeftBales('100', 250)), findsOneWidget);

      await type(tester, bales, '200');
      await pressSave(tester);
      expect((await saved(farm)).stockT, 80);
      expect(find.text(l10n.hayLeftBales('80', 200)), findsOneWidget);
    });

    testWidgets('are counted from a stock in tonnes', (tester) async {
      final farm = await winterFarm();
      await pumpHay(tester, farm: farm);
      // What was typed in tonnes is not meant any more.
      await type(tester, stock, '5');
      await pressText(tester, l10n.hayStockUnit('bales'));
      await type(tester, baleKg, '400');
      await pressSave(tester);
      final hay = await saved(farm);
      expect((hay.stockT, hay.stockDate), (100, day('2026-12-01')));
      expect(find.text(l10n.hayLeftBales('76', 190)), findsOneWidget);
      expect(fieldText(tester, bales), '190');
      await pressText(tester, tonnes);
      expect(fieldText(tester, stock), '76');
    });

    testWidgets('are counted again when only their weight is changed', (
      tester,
    ) async {
      final farm = await winterFarm(baleKg: 400);
      await pumpHay(tester, farm: farm);
      // The second one corrects a mistake in the first one.
      for (final (kg, count) in [('40', '1\u00a0900'), ('380', '200')]) {
        await type(tester, baleKg, kg);
        expect(fieldText(tester, bales), count);
        await pressSave(tester);
        final hay = await saved(farm);
        expect(
          (hay.stockT, hay.stockDate, hay.baleKg),
          (100, day('2026-12-01'), int.parse(kg)),
        );
        expect(fieldText(tester, bales), count);
      }
    });

    testWidgets('typed with another weight are another stock', (tester) async {
      final farm = await winterFarm(baleKg: 400);
      await pumpHay(tester, farm: farm);
      await type(tester, bales, '200');
      await type(tester, baleKg, '350');
      expect(fieldText(tester, bales), '200');
      await pressSave(tester);
      final hay = await saved(farm);
      expect((hay.stockT, hay.stockDate, hay.baleKg), (70, today, 350));
    });

    testWidgets('are not saved with the same weight typed again', (
      tester,
    ) async {
      final farm = await winterFarm(baleKg: 400);
      await pumpHay(tester, farm: farm);
      final before = await saved(farm);
      await type(tester, baleKg, '');
      expect(fieldText(tester, bales), '');
      await type(tester, baleKg, '400');
      expect(fieldText(tester, bales), '190');
      await pressSave(tester);
      expect(await saved(farm), before);
    });

    testWidgets('can be left for tonnes', (tester) async {
      final farm = await winterFarm(baleKg: 400);
      await pumpHay(tester, farm: farm);
      await pressText(tester, tonnes);
      expect(fieldText(tester, stock), '76');
      await pressSave(tester);
      final hay = await saved(farm);
      expect(
        (hay.stockT, hay.stockDate, hay.baleKg),
        (100, day('2026-12-01'), null),
      );
      expect(find.text(l10n.hayLeft('76')), findsOneWidget);
    });
  });

  testWidgets('the addition for frost acts from today until 0', (tester) async {
    final farm = await winterFarm();
    await pumpHay(tester, farm: farm);
    final l20 = l10n.valuePercent('20');
    await pressText(tester, l20);
    expect((await saved(farm)).frost, {today: 20});
    expect(find.text(l10n.hayFrostOn('20')), findsOneWidget);
    expect(result(l10n.hayDaily, '1,2\u00a0т'), findsOneWidget);
    expect(find.text(l10n.hayLeft('76')), findsOneWidget);
    await pressText(tester, l10n.valuePercent('0'));
    expect((await saved(farm)).frostOn(today), 0);
    expect(find.text(l10n.hayFrostOn('20')), findsNothing);
    expect(result(l10n.hayDaily, '1\u00a0т'), findsOneWidget);
  });

  // An overflow fails the test.
  for (final language in ['ru', 'kk']) {
    for (final (size, textScale) in [
      (const Size(320, 568), 1.0),
      (const Size(320, 568), 1.1),
      (const Size(320, 568), 1.2),
      (const Size(360, 640), 2.0),
    ]) {
      testWidgets('$language, $size, text x$textScale: all of it fits', (
        tester,
      ) async {
        final l10n = texts(language);
        final farm = await winterFarm(baleKg: 400);
        await farm.hay.setFrostPercent(30);
        await pumpApp(
          tester,
          farm: farm,
          language: language,
          size: size,
          textScale: textScale,
        );
        await openTab(tester, l10n.tabHay);
        // Not torn in the middle.
        for (final text in ['01.11.2026', '20\u00a0%', '30\u00a0%']) {
          final line = tester.renderObject<RenderParagraph>(find.text(text));
          expect(
            line.size.height,
            lessThan(16 * textScale * 1.4 + 2),
            reason: text,
          );
        }
        // The longest error, in half a line.
        await type(tester, l10n.fieldBaleKg, '');
        await pressText(tester, l10n.save);
        expect(find.text(l10n.errorBaleKg), findsOneWidget);
        expect(cutTexts(tester), isEmpty);
      });
    }
  }
}
