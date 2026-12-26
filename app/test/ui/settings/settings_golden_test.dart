@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/services/sync_service.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  for (final language in ['ru', 'kk']) {
    testWidgets('settings in $language', (tester) async {
      final farm = await sampleFarm();
      await farm.farm.rename('Ақжол');
      farm
        ..members = [
          FarmMember(
            farmId: 'farm',
            userId: 'worker',
            role: MemberRole.worker,
            displayName: 'Азамат',
            createdAt: noon,
          ),
        ]
        ..membership.signIn(MemberRole.owner)
        ..sync.status = const SyncStatus(phase: SyncPhase.saved);
      await pumpApp(
        tester,
        language: language,
        farm: farm,
        size: const Size(393, 2560),
      );
      await press(tester, find.byTooltip(texts(language).settingsTitle));
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/settings_$language.png'),
      );
    });

    testWidgets('settings of a removed worker in $language', (tester) async {
      final farm = await sampleFarm();
      await farm.farm.rename('Ақжол');
      farm
        ..membership.signIn(MemberRole.worker)
        ..sync.status = const SyncStatus(phase: SyncPhase.removed, failed: 2);
      await pumpApp(tester, language: language, farm: farm);
      await press(tester, find.byTooltip(texts(language).settingsTitle));
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/removed_$language.png'),
      );
    });

    testWidgets('the first screen in $language', (tester) async {
      await pumpApp(tester, language: language, firstStart: true);
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/start_$language.png'),
      );
    });

    testWidgets('the code of a farm that cannot be joined in $language', (
      tester,
    ) async {
      final l10n = texts(language);
      final farm = await pumpApp(tester, language: language, firstStart: true);
      farm.membership.isHerdTaken = true;
      await pressText(tester, l10n.startJoin);
      await type(tester, l10n.fieldJoinCode, FakeFarmMembership.code);
      await pressText(tester, l10n.joinSubmit);
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/join_$language.png'),
      );
    });
  }
}
