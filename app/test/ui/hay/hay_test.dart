import 'dart:convert';
import 'dart:io';

import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/hay_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/shell/app_bottom_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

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
      size: const Size(393, 1600),
    );
    await openTab(tester, l10n.tabHay);
    return data;
  }

  /// The line of the result that starts with [label].
  Finder result(String label, String value) => find.descendant(
    of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
    matching: find.text(value),
  );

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

  // The same examples as for `hayCalc`, made by the prototype.
  final examples =
      (json.decode(
            File('test/domain/prototype/examples.json').readAsStringSync(),
          ) as Map)['hay']
          as List;
  for (final (i, (daily, need, lasts, total)) in [
    ('0,37\u00a0т', '66\u00a0т', '162\u00a0дн.', l10n.hayShort('6,4')),
    ('0,11\u00a0т', '22\u00a0т', '357\u00a0дн.', l10n.hayEnough('18')),
    ('0,05\u00a0т', '4,5\u00a0т', '100\u00a0дн.', l10n.hayEnough('0,5')),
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
      for (final group in AnimalGroup.values) {
        await type(
          tester,
          norm(group),
          '${(example['norms'] as Map)[group.code]}',
        );
      }
      expect(result(l10n.hayDaily, daily), findsOneWidget);
      expect(result(l10n.hayNeed('${example['days']}'), need), findsOneWidget);
      expect(result(l10n.hayLasts, lasts), findsOneWidget);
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

  testWidgets('every change is saved at once', (tester) async {
    final farm = await pumpHay(tester);
    await type(tester, days, '200');
    expect((await now(farm.hay.watch())).daysOnHay, 200);
    await type(tester, stock, '40,5');
    expect((await now(farm.hay.watch())).stockT, 40.5);
    await type(tester, norm(AnimalGroup.cow), '12,5');
    final norms = (await now(farm.hay.watch())).norms;
    expect(norms.of(AnimalGroup.cow, today), 12.5);
  });

  testWidgets('a number that is deleted digit by digit stays saved', (
    tester,
  ) async {
    final farm = await pumpHay(tester);
    await farm.hay.setStock(40.5);
    await tester.pumpAndSettle();
    for (final (label, typed) in [
      (days, ['18', '1', '']),
      (stock, ['40,', '40', '4', '']),
      (norm(AnimalGroup.cow), ['1', '']),
    ]) {
      final before = fieldText(tester, label);
      for (final text in typed) {
        await type(tester, label, text);
      }
      expect(fieldText(tester, label), '');
      await leaveField(tester);
      expect(fieldText(tester, label), before);
    }
    final hay = await now(farm.hay.watch());
    expect((hay.daysOnHay, hay.stockT), (180, 40.5));
    expect(hay.norms.of(AnimalGroup.cow, today), 10);
  });

  testWidgets('a number that was not saved is not lost in silence', (
    tester,
  ) async {
    await pumpHay(tester, farm: _FullPhone());
    await type(tester, stock, '5');
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.errorUnknown), findsOneWidget);
  });

  testWidgets('more days than in a year become a year', (tester) async {
    final farm = await pumpHay(tester);
    await type(tester, days, '900');
    expect((await now(farm.hay.watch())).daysOnHay, 366);
    await leaveField(tester);
    expect(fieldText(tester, days), '366');
  });

  testWidgets('a change from another phone does not disturb typing', (
    tester,
  ) async {
    final farm = await pumpHay(tester);
    await type(tester, stock, '40,');
    await farm.hay.setStock(77);
    await farm.hay.setDaysOnHay(150);
    await tester.pumpAndSettle();
    expect(fieldText(tester, stock), '40,');
    expect(fieldText(tester, days), '150');
    await leaveField(tester);
    expect(fieldText(tester, stock), '77');
  });

  testWidgets('a stock that was not entered is an empty field', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('1');
    await pumpHay(tester, farm: farm);
    expect(fieldText(tester, stock), '');
    expect(result(l10n.hayLasts, '—'), findsOneWidget);
    expect(find.textContaining('Не хватает'), findsNothing);
  });

  testWidgets('and stays empty after a digit is typed and erased', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('1');
    await pumpHay(tester, farm: farm);
    await type(tester, stock, '5');
    await type(tester, stock, '');
    await leaveField(tester);
    expect(fieldText(tester, stock), '');
    expect(result(l10n.hayLasts, '—'), findsOneWidget);
  });

  testWidgets('without animals there is nothing to compare', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.hay.setStock(10);
    await pumpHay(tester, farm: farm);
    expect(result(l10n.hayDaily, '0\u00a0т'), findsOneWidget);
    expect(result(l10n.hayLasts, '—'), findsOneWidget);
    expect(find.text(l10n.hayEnough('10')), findsNothing);
  });
}
