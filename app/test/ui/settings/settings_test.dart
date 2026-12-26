import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/remote/auth_client.dart';
import 'package:app/data/services/sync_service.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/settings/farm_card.dart';
import 'package:app/ui/settings/groups_card.dart';
import 'package:app/ui/settings/photos_mobile.dart';
import 'package:app/ui/settings/share_text.dart';
import 'package:app/ui/today/today_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

FarmMember _member(
  String id, {
  MemberRole role = MemberRole.worker,
  String? name,
}) => FarmMember(
  farmId: 'farm',
  userId: id,
  role: role,
  displayName: name,
  createdAt: noon,
);

Op _refused(
  OpEntity entity,
  String entityId,
  Map<String, Object?> patch,
  String error,
) => Op(
  opId: newId(),
  entity: entity,
  entityId: entityId,
  patch: patch,
  clientTs: noon,
  deviceId: 'phone',
  status: OpStatus.failed,
  error: error,
);

void main() {
  final l10n = texts('ru');
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<FakeFarm> open(
    WidgetTester tester, {
    MemberRole? role,
    FakeFarm? farm,
    String language = 'ru',
    Size size = iPhonePro,
    double textScale = 1,
    List<Override> overrides = const [],
  }) async {
    final data = farm ?? FakeFarm(now: () => noon);
    if (role != null) {
      data.membership.signIn(role);
      data.sync.status = const SyncStatus(phase: SyncPhase.saved);
    }
    await pumpApp(
      tester,
      farm: data,
      language: language,
      size: size,
      textScale: textScale,
      overrides: overrides,
    );
    await press(tester, find.byTooltip(texts(language).settingsTitle));
    return data;
  }

  Future<Farm> farmOf(FakeFarm farm) => now(farm.farm.watch());

  testWidgets('the farm can be renamed', (tester) async {
    final farm = await open(tester);
    await type(tester, l10n.fieldFarmName, ' Ақжол ');
    await press(
      tester,
      find.descendant(
        of: find.byType(FarmCard),
        matching: find.text(l10n.save),
      ),
    );
    expect((await farmOf(farm)).name, 'Ақжол');
    await type(tester, l10n.fieldFarmName, ' ');
    await press(
      tester,
      find.descendant(
        of: find.byType(FarmCard),
        matching: find.text(l10n.save),
      ),
    );
    expect(find.text(l10n.errorFarmName), findsOneWidget);
    expect((await farmOf(farm)).name, 'Ақжол');
  });

  testWidgets('a farm that is only on this phone can be created or joined', (
    tester,
  ) async {
    final farm = await open(tester);
    expect(find.text(l10n.settingsJoinCode), findsNothing);
    expect(find.text(l10n.settingsSyncNow), findsNothing);
    await pressText(tester, l10n.startJoin);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await pressText(tester, l10n.startCreate);
    await type(tester, l10n.fieldFarmName, 'Ақжол');
    await pressText(tester, l10n.startCreate);
    expect(find.text('NEW234'), findsOneWidget);
    expect((await farmOf(farm)).joinCode, 'NEW234');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TodayScreen), findsOneWidget);
  });

  testWidgets('without a server nothing that needs it is offered', (
    tester,
  ) async {
    await open(tester, farm: FakeFarm(hasServer: false));
    expect(find.text(l10n.fieldFarmName), findsOneWidget);
    for (final label in [
      l10n.startCreate,
      l10n.startJoin,
      l10n.settingsMembers,
      l10n.settingsRecoveryKey,
      l10n.settingsSyncNow,
    ]) {
      expect(find.text(label), findsNothing, reason: label);
    }
  });

  testWidgets('the code can be sent and changed', (tester) async {
    final shared = <String>[];
    await open(
      tester,
      role: MemberRole.owner,
      overrides: [
        shareTextProvider.overrideWithValue(
          (text, {required origin}) async => shared.add(text),
        ),
      ],
    );
    await pressText(tester, l10n.settingsJoinCodeShare);
    expect(shared, ['${l10n.settingsJoinCode}: TEST22']);
    await pressText(tester, l10n.settingsJoinCodeChange);
    await pressText(tester, l10n.cancel);
    expect(find.text('TEST22'), findsOneWidget);
    await pressText(tester, l10n.settingsJoinCodeChange);
    await tester.tap(find.text(l10n.settingsJoinCodeChange).last);
    await tester.pumpAndSettle();
    expect(find.text('CHANGE'), findsOneWidget);
  });

  testWidgets('without a network the code stays and the reason is shown', (
    tester,
  ) async {
    final farm = await open(tester, role: MemberRole.owner);
    farm.membership.failure = AuthFailureKind.network;
    await pressText(tester, l10n.settingsJoinCodeChange);
    await tester.tap(find.text(l10n.settingsJoinCodeChange).last);
    await tester.pumpAndSettle();
    expect(find.text('TEST22'), findsOneWidget);
    expect(find.text(l10n.errorNetwork), findsOneWidget);
  });

  testWidgets('the owner removes a worker, but not themselves', (tester) async {
    final farm = FakeFarm(now: () => noon)
      ..members = [_member('a', name: 'Азамат'), _member('b')];
    await open(tester, role: MemberRole.owner, farm: farm);
    expect(find.text(l10n.memberRemove), findsNWidgets(2));
    // Without a name the role and the date tell who it is.
    final since = l10n.memberSince('25 декабря 2026');
    expect(find.textContaining(since), findsNWidgets(3));
    final button = find.widgetWithText(OutlinedButton, l10n.memberRemove).first;
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text(l10n.memberRemoveConfirm('Азамат')), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, l10n.memberRemove));
    await tester.pumpAndSettle();
    expect(find.text('Азамат'), findsNothing);
    expect(find.text('CHANGE'), findsOneWidget);
    expect(await now(farm.farm.watchMembers()), hasLength(2));
  });

  testWidgets('a worker cannot remove anyone or change the code', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon)
      ..members = [_member('a', role: MemberRole.owner, name: 'Ерлан')];
    await open(tester, role: MemberRole.worker, farm: farm);
    expect(find.text('Ерлан'), findsOneWidget);
    expect(find.text(l10n.memberRemove), findsNothing);
    expect(find.text(l10n.settingsJoinCodeChange), findsNothing);
  });

  testWidgets('a worker who was removed is told so and can enter a new code', (
    tester,
  ) async {
    final farm = await open(tester, role: MemberRole.worker);
    expect(find.text('TEST22'), findsOneWidget);
    expect(find.text(l10n.settingsRemoved), findsNothing);
    farm.sync.status = const SyncStatus(phase: SyncPhase.removed);
    await tester.pumpAndSettle();
    expect(find.text(l10n.settingsRemoved), findsOneWidget);
    expect(find.text(l10n.settingsRemovedHint), findsOneWidget);
    // The server would refuse the rest, and the old code does not work.
    for (final text in [
      'TEST22',
      l10n.settingsMembers,
      l10n.settingsRecoveryKey,
      l10n.settingsSyncNow,
    ]) {
      expect(find.text(text), findsNothing, reason: text);
    }

    await pressText(tester, l10n.startJoin);
    await type(tester, l10n.fieldJoinCode, 'TEST22');
    await pressText(tester, l10n.joinSubmit);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect((await farmOf(farm)).name, 'Other');
    // The exchange has given up on the farm and does not try by itself.
    expect(farm.sync.syncs, 1);
  });

  testWidgets('a removed worker does not lose refused changes by mistake', (
    tester,
  ) async {
    final farm = await open(tester, role: MemberRole.worker);
    final name = (await farmOf(farm)).name;
    farm.sync
      ..status = const SyncStatus(phase: SyncPhase.removed, failed: 1)
      ..failed = [
        _refused(OpEntity.animals, 'a', {'tag': '1'}, 'forbidden'),
      ];
    await tester.pumpAndSettle();
    // «Only the owner can do this» would be a wrong explanation.
    expect(find.text(l10n.failedTitle), findsNothing);

    await pressText(tester, l10n.startJoin);
    await type(tester, l10n.fieldJoinCode, 'TEST22');
    await pressText(tester, l10n.joinSubmit);
    expect(find.text(l10n.joinOtherConfirm(1)), findsOneWidget);
    await pressText(tester, l10n.cancel);
    expect((await farmOf(farm)).name, name);
    expect(await now(farm.sync.watchFailed()), hasLength(1));

    await pressText(tester, l10n.joinSubmit);
    await tester.tap(find.text(l10n.joinSubmit).last);
    await tester.pumpAndSettle();
    expect(find.byType(TodayScreen), findsOneWidget);
    expect((await farmOf(farm)).name, 'Other');
    expect(await now(farm.sync.watchFailed()), isEmpty);
  });

  testWidgets('the owner is not offered to join another farm', (tester) async {
    await open(tester, role: MemberRole.owner);
    expect(find.text(l10n.startJoin), findsNothing);
  });

  testWidgets('ages of the groups are saved', (tester) async {
    final farm = await open(tester);
    await type(tester, l10n.settingsCalfUntil, '10');
    await type(tester, l10n.settingsHeiferUntil, '28');
    await press(
      tester,
      find.descendant(
        of: find.byType(GroupsCard),
        matching: find.text(l10n.save),
      ),
    );
    expect(
      (await farmOf(farm)).settings,
      const FarmSettings(calfUntilMonths: 10, heiferUntilMonths: 28),
    );
    for (final wrong in ['', '0', '121']) {
      await type(tester, l10n.settingsCalfUntil, wrong);
      await press(
        tester,
        find.descendant(
          of: find.byType(GroupsCard),
          matching: find.text(l10n.save),
        ),
      );
      expect(find.text(l10n.errorMonths), findsOneWidget, reason: wrong);
    }
    expect((await farmOf(farm)).settings.calfUntilMonths, 10);
  });

  testWidgets('a change of the ages on another phone is shown', (tester) async {
    final farm = await open(tester);
    await farm.farm.saveSettings(const FarmSettings(calfUntilMonths: 9));
    await tester.pumpAndSettle();
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('the language can be chosen', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.byType(SegmentedButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<String>),
        matching: find.text('ҚАЗ'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(texts('kk').settingsLanguage), findsOneWidget);
  });

  testWidgets('a sync can be started by hand', (tester) async {
    final farm = await open(tester, role: MemberRole.worker);
    await pressText(tester, l10n.settingsSyncNow);
    expect(farm.sync.syncs, 1);
  });

  testWidgets('refused changes are listed and can be sent again', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    final id = await farm.addAnimal('0412');
    farm.sync.failed = [
      _refused(OpEntity.animals, id, {'deleted_at': 'x'}, 'forbidden'),
      _refused(OpEntity.weighings, newId(), {'animal_id': id}, 'not_found'),
      _refused(OpEntity.animals, newId(), {'tag': '0999'}, 'invalid'),
      _refused(OpEntity.farms, 'farm', {'name': 'x'}, 'forbidden'),
    ];
    await open(tester, role: MemberRole.worker, farm: farm);
    expect(find.text(l10n.failedTitle), findsOneWidget);
    final forbidden = l10n.failedReason('forbidden');
    expect(find.text('№ 0412. $forbidden'), findsOneWidget);
    expect(
      find.text('№ 0412. ${l10n.failedReason('not_found')}'),
      findsOneWidget,
    );
    expect(
      find.text('№ 0999. ${l10n.failedReason('invalid')}'),
      findsOneWidget,
    );
    expect(find.text(forbidden), findsOneWidget);
    await pressText(tester, l10n.failedRetry);
    expect(find.text(l10n.failedTitle), findsNothing);
  });

  testWidgets('photos over the mobile network are asked about only where '
      'photos are taken', (tester) async {
    await open(tester);
    expect(find.text(l10n.settingsPhotosMobile), findsNothing);

    await tester.pumpWidget(const SizedBox());
    final farm = FakeFarm(now: () => noon)..lidar.supported = true;
    await open(tester, farm: farm);
    expect(await readPhotosMobile(), isFalse);
    final choice = find.byType(Switch);
    await tester.ensureVisible(choice);
    await tester.pumpAndSettle();
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(choice).value, isTrue);
    expect(await readPhotosMobile(), isTrue);
  });

  testWidgets('a recovery key is made, shown and copied', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await open(tester, role: MemberRole.owner);
    expect(find.text(l10n.settingsRecoveryKeyReplaces), findsOneWidget);
    await pressText(tester, l10n.settingsRecoveryKeyCreate);
    // In groups, to be copied by hand without mistakes.
    expect(find.text('ABCD EFGH JKLM NPQR STUV WXYZ 23'), findsOneWidget);
    expect(find.text(l10n.settingsRecoveryKeyOnce), findsOneWidget);
    await pressText(tester, 'Копировать');
    expect(copied, 'ABCD EFGH JKLM NPQR STUV WXYZ 23');
  });

  for (final language in ['ru', 'kk']) {
    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 2.0),
      (const Size(1280, 800), 1.0),
    ]) {
      testWidgets('$language ${size.width}, text x$scale: fits', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final farm = FakeFarm(now: () => noon)
          ..members = [_member('a', name: 'Азамат Нұрғалиев'), _member('b')]
          ..lidar.supported = true;
        await open(
          tester,
          role: MemberRole.owner,
          farm: farm,
          language: language,
          size: size,
          textScale: scale,
        );
        for (var screen = 0; screen < 12; screen++) {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await tester.drag(
            find.byType(CustomScrollView).last,
            Offset(0, -size.height * .6),
          );
          await tester.pumpAndSettle();
        }
        semantics.dispose();
      });
    }
  }
}
