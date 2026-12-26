@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);

    testWidgets('animals that leave in $language', (tester) async {
      final farm = FakeFarm(now: () => noon)
        ..members = [
          FarmMember(
            farmId: 'farm',
            userId: 'worker',
            role: MemberRole.worker,
            displayName: 'Азамат',
            createdAt: noon,
          ),
        ];
      for (var i = 1; i < 7; i++) {
        await farm.addAnimal(
          '050$i',
          sex: Sex.male,
          born: '2025-03-0$i',
          inzh: 'KZL11234567$i',
          weighed: scale('2026-11-20', 380 + i * 3.5),
        );
      }
      await farm.addAnimal('0412', born: '2020-04-01');
      await farm.addAnimal('0412/1', born: '2026-12-10', noTag: true);
      await farm.addAnimal('0601', born: '2025-01-01', bought: '2026-12-05');
      await farm.addAnimal('0120', species: Species.sheep);
      final mutton = await farm.addAnimal('0121', species: Species.sheep);
      await farm.animals.leave(
        mutton,
        date: day('2026-12-18'),
        reason: LeftReason.slaughtered,
        kg: 61,
      );
      await pumpApp(
        tester,
        language: language,
        farm: farm,
        // The whole report without scrolling.
        size: const Size(393, 1480),
      );
      Future<void> look(String name) async {
        // Without the message about the last change.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MalEsebiApp),
          matchesGoldenFile('goldens/${name}_$language.png'),
        );
      }

      await openTab(tester, l10n.tabHerd);
      await press(tester, find.textContaining('№ 0501 · '));
      await pressText(tester, l10n.leaveTitle);
      await pressText(tester, l10n.leftReason('sold'));
      await type(tester, l10n.fieldFirstWeight, '412,5');
      await type(tester, l10n.fieldSalePrice, '350000');
      await look('leave');
      await pressText(tester, l10n.leaveSubmit);
      final sold = (await now(farm.animals.watchAnimal('0501-m')))!;
      farm.receive(sold.copyWith(updatedBy: 'worker'));
      await tester.pumpAndSettle();
      await look('left_card');

      await openTab(tester, l10n.tabHerd);
      await press(tester, find.textContaining('${l10n.filterLeft} '));
      await look('left_list');
      await pressText(tester, l10n.markMany);
      await pressText(tester, l10n.leftReason('sold'));
      for (final i in [2, 3]) {
        await type(tester, l10n.fieldTag, '050$i');
        await type(tester, l10n.fieldFirstWeight, '40$i');
        await type(tester, l10n.fieldSalePrice, '34${i}000');
        await pressText(tester, l10n.leaveSubmit);
      }
      await type(tester, l10n.fieldTag, '0504');
      await look('mark_left');

      await openTab(tester, l10n.tabHerd);
      await pressText(tester, l10n.movementTitle);
      await press(tester, find.text(l10n.movementRow('sold')).first);
      await look('movement');
    });
  }
}
