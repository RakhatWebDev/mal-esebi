@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    testWidgets('card of an animal in $language', (tester) async {
      final farm = FakeFarm(now: () => noon);
      final id = await farm.addAnimal('0412', born: '2021-10-20');
      for (final weighing in [
        scale('2026-06-01', 430),
        scale('2026-08-20', 471.5),
        scale('2026-11-01', 512.5),
        WeighingDraft(
          date: day('2026-12-01'),
          kg: 520,
          source: WeighingSource.photo,
          kgLow: 470,
          kgHigh: 570,
        ),
      ]) {
        await farm.weighings.add(id, weighing);
      }
      await pumpApp(
        tester,
        language: language,
        farm: farm,
        // The whole card without scrolling.
        size: const Size(393, 1480),
      );
      await openTab(tester, texts(language).tabHerd);
      await press(tester, find.textContaining('№ 0412 · '));
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/animal_$language.png'),
      );
    });
  }
}
