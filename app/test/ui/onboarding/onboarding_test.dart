import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/remote/auth_client.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/onboarding/first_start.dart';
import 'package:app/ui/settings/settings_screen.dart';
import 'package:app/ui/shell/router.dart';
import 'package:app/ui/today/today_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../form_actions.dart';
import '../pump_app.dart';

void main() {
  final l10n = texts('ru');
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<FakeFarm> start(WidgetTester tester) =>
      pumpApp(tester, firstStart: true);
  Future<Farm> farmOf(FakeFarm farm) => now(farm.farm.watch());

  testWidgets('the first screen is not shown again', (tester) async {
    await pumpApp(tester);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.text(l10n.startCreate), findsNothing);
  });

  testWidgets('«Позже» opens the app at once and for good', (tester) async {
    final farm = await start(tester);
    expect(find.text(l10n.startTitle), findsOneWidget);
    expect(await wasStartPostponed(), isFalse);
    await pressText(tester, l10n.startLater);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect(await wasStartPostponed(), isTrue);
    expect(farm.membership.requests, 0);
  });

  testWidgets('the owner creates a farm and sees the code', (tester) async {
    final farm = await start(tester);
    await pressText(tester, l10n.startCreate);
    await type(tester, l10n.fieldFarmName, 'Ақжол');
    await type(tester, l10n.fieldMemberName, ' Ерлан ');
    await pressText(tester, l10n.startCreate);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('NEW234'), findsOneWidget);
    expect(find.text(l10n.doneFarmCreated('NEW234')), findsOneWidget);
    expect((await farmOf(farm)).name, 'Ақжол');
    expect((await now(farm.farm.watchMembers())).single.displayName, 'Ерлан');
    await pressText(tester, l10n.back);
    expect(find.byType(TodayScreen), findsOneWidget);
  });

  testWidgets('a farm needs a name', (tester) async {
    final farm = await start(tester);
    await pressText(tester, l10n.startCreate);
    await type(tester, l10n.fieldFarmName, '  ');
    await pressText(tester, l10n.startCreate);
    expect(find.text(l10n.errorFarmName), findsOneWidget);
    expect(farm.membership.requests, 0);
  });

  testWidgets('a farm that is already on the server needs its key', (
    tester,
  ) async {
    final farm = await start(tester);
    farm.membership.isTaken = true;
    await pressText(tester, l10n.startCreate);
    await type(tester, l10n.fieldFarmName, 'Ақжол');
    await pressText(tester, l10n.startCreate);
    expect(find.text(l10n.errorFarmTaken), findsOneWidget);
    await pressText(tester, l10n.startRestore);
    await type(tester, l10n.settingsRecoveryKey, FakeFarmMembership.key);
    await pressText(tester, l10n.startRestore);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect((await farmOf(farm)).name, 'Other');
  });

  testWidgets('a worker joins by code', (tester) async {
    final farm = await start(tester);
    await pressText(tester, l10n.startJoin);
    await type(tester, l10n.fieldJoinCode, ' test-22');
    await type(tester, l10n.fieldMemberName, 'Азамат');
    await pressText(tester, l10n.joinSubmit);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.text(l10n.doneJoined('Other')), findsOneWidget);
    final me = (await now(farm.farm.watchMembers())).single;
    expect((me.role, me.displayName), (MemberRole.worker, 'Азамат'));
  });

  testWidgets('a wrong code is explained and can be corrected', (tester) async {
    await start(tester);
    await pressText(tester, l10n.startJoin);
    await type(tester, l10n.fieldJoinCode, 'WRONG2');
    await pressText(tester, l10n.joinSubmit);
    expect(find.text(l10n.errorJoinCode), findsOneWidget);
    await type(tester, l10n.fieldJoinCode, 'TEST22');
    expect(find.text(l10n.errorJoinCode), findsNothing);
    await pressText(tester, l10n.joinSubmit);
    expect(find.byType(TodayScreen), findsOneWidget);
  });

  for (final (choice, field, secret, submit) in [
    (
      l10n.startJoin,
      l10n.fieldJoinCode,
      FakeFarmMembership.code,
      l10n.joinSubmit,
    ),
    (
      l10n.startRestore,
      l10n.settingsRecoveryKey,
      FakeFarmMembership.key,
      l10n.startRestore,
    ),
  ]) {
    testWidgets('«$choice» leaves the animals of another farm there', (
      tester,
    ) async {
      final farm = await pumpApp(
        tester,
        firstStart: true,
        size: const Size(320, 568),
        textScale: 2,
      );
      farm.membership.isHerdTaken = true;
      await pressText(tester, choice);
      await type(tester, field, secret);
      await pressText(tester, submit);
      final explanation = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text(l10n.errorJoinOther),
          matching: find.byType(RichText),
        ),
      );
      expect(explanation.didExceedMaxLines, isFalse);
      expect((await farmOf(farm)).name, isNot('Other'));
      await type(tester, field, 'x');
      expect(find.text(l10n.errorJoinOther), findsNothing);
    });
  }

  testWidgets('a code of a wrong length is not sent: attempts are limited', (
    tester,
  ) async {
    final farm = await start(tester);
    await pressText(tester, l10n.startJoin);
    for (final code in ['', 'TEST', 'TEST222']) {
      await type(tester, l10n.fieldJoinCode, code);
      await pressText(tester, l10n.joinSubmit);
      expect(find.text(l10n.errorJoinCode), findsOneWidget, reason: code);
    }
    expect(farm.membership.requests, 0);
  });

  for (final (kind, message) in [
    (AuthFailureKind.network, l10n.errorNetwork),
    (AuthFailureKind.tooManyAttempts, l10n.errorTooManyAttempts),
    (AuthFailureKind.unknown, l10n.errorUnknown),
  ]) {
    testWidgets('failure ${kind.name} is explained, nothing is lost', (
      tester,
    ) async {
      final farm = await start(tester);
      farm.membership.failure = kind;
      await pressText(tester, l10n.startJoin);
      await type(tester, l10n.fieldJoinCode, 'TEST22');
      await pressText(tester, l10n.joinSubmit);
      expect(find.text(message), findsOneWidget);
      farm.membership.failure = null;
      await pressText(tester, l10n.joinSubmit);
      expect(find.byType(TodayScreen), findsOneWidget);
    });
  }

  testWidgets('a recovery key opens the farm on a new phone', (tester) async {
    final farm = await start(tester);
    await pressText(tester, l10n.startRestore);
    await type(tester, l10n.settingsRecoveryKey, 'ABCDE');
    await pressText(tester, l10n.startRestore);
    expect(find.text(l10n.errorRecoveryKey), findsOneWidget);
    expect(farm.membership.requests, 0);
    await type(tester, l10n.settingsRecoveryKey, FakeFarmMembership.key);
    await pressText(tester, l10n.startRestore);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect((await farmOf(farm)).name, 'Other');
  });

  group('an old address in the browser', () {
    Future<void> goTo(WidgetTester tester, String route) async {
      GoRouter.of(tester.element(find.byType(TodayScreen))).go(route);
      await tester.pumpAndSettle();
    }

    testWidgets('leads the owner to the app', (tester) async {
      final farm = FakeFarm()..membership.signIn(MemberRole.owner);
      await pumpApp(tester, farm: farm);
      for (final route in [Routes.start, Routes.createFarm, Routes.joinFarm]) {
        await goTo(tester, route);
        expect(find.byType(TodayScreen), findsOneWidget, reason: route);
      }
    });

    testWidgets('lets a worker only enter another code', (tester) async {
      final farm = FakeFarm()..membership.signIn(MemberRole.worker);
      await pumpApp(tester, farm: farm);
      for (final route in [Routes.start, Routes.createFarm]) {
        await goTo(tester, route);
        expect(find.byType(TodayScreen), findsOneWidget, reason: route);
      }
      await goTo(tester, Routes.joinFarm);
      expect(find.text(l10n.fieldJoinCode), findsOneWidget);
    });

    testWidgets('leads to the app when it has no server', (tester) async {
      await pumpApp(tester, farm: FakeFarm(hasServer: false));
      await goTo(tester, Routes.start);
      expect(find.byType(TodayScreen), findsOneWidget);
    });
  });

  testWidgets('the browser forgets the first screen when it is left', (
    tester,
  ) async {
    final reported = <Map<Object?, Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      (call) async {
        if (call.method == 'routeInformationUpdated') {
          reported.add(call.arguments as Map<Object?, Object?>);
        }
        return null;
      },
    );
    await start(tester);
    await pressText(tester, l10n.startLater);
    expect(reported.last['uri'], Routes.today);
    expect(reported.last['replace'], isTrue);
  });

  testWidgets('Back returns to the choice', (tester) async {
    await start(tester);
    await pressText(tester, l10n.startJoin);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(l10n.startLater), findsOneWidget);
  });

  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);
    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 2.0),
      (const Size(1280, 800), 1.0),
    ]) {
      testWidgets('$language ${size.width}, text x$scale: fits', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        for (final form in [
          null,
          l10n.startCreate,
          l10n.startJoin,
          l10n.startRestore,
        ]) {
          await tester.pumpWidget(const SizedBox());
          await pumpApp(
            tester,
            language: language,
            size: size,
            textScale: scale,
            firstStart: true,
          );
          if (form != null) await pressText(tester, form);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
        semantics.dispose();
      });
    }
  }
}
