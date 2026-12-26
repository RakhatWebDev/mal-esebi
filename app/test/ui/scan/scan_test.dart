import 'dart:async';

import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/services/sync_service.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/add/add_screen.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/animal/leave_row.dart';
import 'package:app/ui/animal/tag_screen.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/herd/herd_screen.dart';
import 'package:app/ui/reports/mark_left_screen.dart';
import 'package:app/ui/scan/scan_button.dart';
import 'package:app/ui/scan/scan_screen.dart';
import 'package:app/ui/scan/tag_camera.dart';
import 'package:app/ui/settings/settings_screen.dart';
import 'package:app/ui/shell/router.dart';
import 'package:app/ui/shell/sync_badge.dart';
import 'package:app/ui/weigh/weigh_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';
import 'fake_camera.dart';

const _cow = (tag: '0412', inzh: 'KZL112345678', bar: '39807112345678');
const _new = (inzh: 'KZL287654321', serial: '87654321', bar: '39807287654321');

Future<FakeFarm> _farm() async {
  final farm = FakeFarm(now: () => noon);
  await farm.addAnimal(_cow.tag, inzh: _cow.inzh);
  await farm.addAnimal('0413', sex: Sex.male);
  await farm.addAnimal('0412/1', born: '2026-12-15', noTag: true);
  return farm;
}

/// Opens the scanner with the button of the screen that is open.
Future<void> _openScanner(WidgetTester tester) async {
  await press(tester, find.byType(ScanButton));
  expect(find.byType(ScanScreen), findsOneWidget);
}

void main() {
  final l10n = texts('ru');
  late FakeCamera camera;
  setUp(() => camera = FakeCamera());

  Future<FakeFarm> open(
    WidgetTester tester,
    String tab, {
    FakeFarm? farm,
    String language = 'ru',
  }) async {
    final data = farm ?? await _farm();
    await pumpApp(
      tester,
      farm: data,
      language: language,
      overrides: [tagCameraProvider.overrideWithValue(() => camera)],
    );
    await openTab(tester, tab);
    return data;
  }

  Future<void> scan(WidgetTester tester, String code) async {
    camera.scan(code);
    await tester.pumpAndSettle();
  }

  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);

    group(language, () {
      testWidgets('«Стадо» opens the card of the scanned animal', (
        tester,
      ) async {
        await open(tester, l10n.tabHerd, language: language);
        await _openScanner(tester);
        expect(find.text(l10n.scanTitle), findsOneWidget);
        expect(find.text(l10n.scanHint), findsOneWidget);
        expect(find.text(l10n.scanLight), findsOneWidget);
        expect(field(l10n.scanByHand), findsOneWidget);
        await scan(tester, _cow.bar);
        expect(find.byType(ScanScreen), findsNothing);
        expect(camera.isDisposed, isTrue);
        expect(
          tester.widget<AnimalScreen>(find.byType(AnimalScreen)).id,
          '0412-f',
        );
      });

      testWidgets('an unknown number goes to the form for a new animal', (
        tester,
      ) async {
        final farm = await open(tester, l10n.tabHerd, language: language);
        await _openScanner(tester);
        await scan(tester, _new.bar);
        expect(find.text(l10n.scanNotFound), findsOneWidget);
        await pressText(tester, l10n.emptyAddOne);
        expect(find.byType(ScanScreen), findsNothing);
        expect(find.byType(AddScreen), findsOneWidget);
        expect(fieldText(tester, l10n.fieldTag), _new.serial);
        expect(fieldText(tester, l10n.fieldInzh), _new.inzh);
        await press(tester, find.widgetWithText(OutlinedButton, l10n.tabToday));
        await pressText(tester, l10n.save);
        final sheep = await farm.animal(_new.serial);
        expect((sheep.species, sheep.inzh), (Species.sheep, _new.inzh));
      });

      for (final (state, message) in [
        (CameraState.noAccess, l10n.cameraNoAccess),
        (CameraState.broken, l10n.scanNoCamera),
      ]) {
        testWidgets('${state.name} is explained, and a number can be typed', (
          tester,
        ) async {
          camera.result = state;
          await open(tester, l10n.tabHerd, language: language);
          await _openScanner(tester);
          expect(find.text(message), findsOneWidget);
          expect(find.text(l10n.scanHint), findsNothing);
          await type(tester, l10n.scanByHand, '0413');
          await press(tester, find.byType(AnimalRow));
          expect(
            tester.widget<AnimalScreen>(find.byType(AnimalScreen)).id,
            '0413-m',
          );
        });
      }

      testWidgets('a code that is not from a tag is explained', (tester) async {
        await open(tester, l10n.tabHerd, language: language);
        await _openScanner(tester);
        await scan(tester, '4870001234567');
        expect(find.text(l10n.scanNotTag), findsOneWidget);
        await scan(tester, _cow.bar);
        expect(find.byType(AnimalScreen), findsOneWidget);
      });
    });
  }

  group('several animals with one number', () {
    testWidgets('are a list to choose from', (tester) async {
      final farm = await _farm();
      await farm.addAnimal('0999', sex: Sex.male, inzh: _cow.inzh);
      await open(tester, l10n.tabHerd, farm: farm);
      await _openScanner(tester);
      await scan(tester, _cow.bar);
      expect(find.text(l10n.scanSeveral), findsOneWidget);
      expect(find.byType(AnimalRow), findsNWidgets(2));
      await press(tester, find.textContaining('№ 0999 · '));
      expect(find.byType(ScanScreen), findsNothing);
      expect(
        tester.widget<AnimalScreen>(find.byType(AnimalScreen)).id,
        '0999-m',
      );
    });
  });

  group('«Вес»', () {
    testWidgets('gets the tag and waits for the weight', (tester) async {
      await open(tester, l10n.tabWeigh);
      await type(tester, l10n.fieldTag, '9');
      await _openScanner(tester);
      await scan(tester, _cow.bar);
      expect(find.byType(WeighScreen), findsOneWidget);
      expect(fieldText(tester, l10n.fieldTag), _cow.tag);
      expect(find.byType(AnimalRow), findsOneWidget);
      expect(
        tester.widget<TextField>(field(l10n.fieldKg)).focusNode!.hasFocus,
        isTrue,
      );
    });

    testWidgets('stays as it was when the scanner is closed', (tester) async {
      await open(tester, l10n.tabWeigh);
      await type(tester, l10n.fieldTag, '0413');
      await type(tester, l10n.fieldKg, '300');
      await _openScanner(tester);
      await pressText(tester, l10n.cancel);
      expect(find.byType(ScanScreen), findsNothing);
      expect(camera.isDisposed, isTrue);
      expect(fieldText(tester, l10n.fieldTag), '0413');
      expect(fieldText(tester, l10n.fieldKg), '300');
    });
  });

  group('«Добавить»', () {
    testWidgets('gets the number, the tag and the species', (tester) async {
      await open(tester, l10n.tabAdd);
      await _openScanner(tester);
      await scan(tester, _new.bar);
      expect(find.byType(ScanScreen), findsNothing);
      expect(fieldText(tester, l10n.fieldTag), _new.serial);
      expect(fieldText(tester, l10n.fieldInzh), _new.inzh);
      // The first tag was scanned by mistake.
      camera = FakeCamera();
      await _openScanner(tester);
      await scan(tester, '39807112340000');
      expect(fieldText(tester, l10n.fieldTag), '12340000');
      expect(fieldText(tester, l10n.fieldInzh), 'KZL112340000');
    });

    testWidgets('keeps the tag that a person has typed', (tester) async {
      await open(tester, l10n.tabAdd);
      await type(tester, l10n.fieldTag, '77');
      await _openScanner(tester);
      await scan(tester, _new.bar);
      expect(fieldText(tester, l10n.fieldTag), '77');
      expect(fieldText(tester, l10n.fieldInzh), _new.inzh);
    });

    testWidgets('takes a typed number too', (tester) async {
      await open(tester, l10n.tabAdd);
      await _openScanner(tester);
      await press(tester, find.byIcon(Icons.check));
      expect(find.byType(ScanScreen), findsOneWidget);
      await type(tester, l10n.scanByHand, ' 0777 ');
      await press(tester, find.byIcon(Icons.check));
      expect(find.byType(ScanScreen), findsNothing);
      expect(fieldText(tester, l10n.fieldTag), '0777');
      expect(fieldText(tester, l10n.fieldInzh), '');
    });

    testWidgets('tells at once that the number is taken', (tester) async {
      await open(tester, l10n.tabAdd);
      await _openScanner(tester);
      await scan(tester, _cow.bar);
      expect(find.text(l10n.errorInzhTaken(_cow.tag)), findsOneWidget);
    });

    testWidgets('an animal with a scanned tag is not without a tag', (
      tester,
    ) async {
      await open(tester, l10n.tabAdd);
      await pressText(tester, l10n.fieldTagTemp);
      expect(find.text(l10n.fieldInzh), findsNothing);
      await _openScanner(tester);
      await scan(tester, _new.bar);
      expect(fieldText(tester, l10n.fieldTag), _new.serial);
      expect(fieldText(tester, l10n.fieldInzh), _new.inzh);
    });

    testWidgets('a number from another section replaces the form for a group', (
      tester,
    ) async {
      await open(tester, l10n.tabAdd);
      await pressText(tester, l10n.addMany);
      await openTab(tester, l10n.tabWeigh);
      await _openScanner(tester);
      await type(tester, l10n.scanByHand, '7777');
      await pressText(tester, l10n.emptyAddOne);
      expect(fieldText(tester, l10n.fieldTag), '7777');
      // Only once.
      await type(tester, l10n.fieldTag, '');
      await openTab(tester, l10n.tabHerd);
      await openTab(tester, l10n.tabAdd);
      expect(fieldText(tester, l10n.fieldTag), '');
    });

    testWidgets('a typed number does not keep the scanned ИНЖ of another tag', (
      tester,
    ) async {
      await open(tester, l10n.tabAdd);
      await _openScanner(tester);
      await scan(tester, _new.bar);
      camera = FakeCamera();
      await _openScanner(tester);
      await type(tester, l10n.scanByHand, '0777');
      await press(tester, find.byIcon(Icons.check));
      expect(fieldText(tester, l10n.fieldTag), '0777');
      expect(fieldText(tester, l10n.fieldInzh), '');
    });

    testWidgets('the tag of a wrong animal goes away with its number', (
      tester,
    ) async {
      await open(tester, l10n.tabAdd);
      await _openScanner(tester);
      await scan(tester, _cow.bar);
      expect(find.text(l10n.errorInzhTaken(_cow.tag)), findsOneWidget);
      await type(tester, l10n.fieldInzh, '');
      camera = FakeCamera();
      await _openScanner(tester);
      await scan(tester, _new.bar);
      expect(fieldText(tester, l10n.fieldTag), _new.serial);
      expect(fieldText(tester, l10n.fieldInzh), _new.inzh);
    });

    testWidgets('a calf does not get the tag of its mother', (tester) async {
      await open(tester, l10n.tabAdd);
      await _openScanner(tester);
      await scan(tester, _cow.bar);
      await pressText(tester, l10n.fieldTagTemp);
      expect(fieldText(tester, l10n.fieldTag), '');
      await type(tester, l10n.fieldMother, _cow.tag);
      expect(fieldText(tester, l10n.fieldTag), '0412/2');
      // Its own tag was already put on.
      await type(tester, l10n.fieldTag, '0412/3');
      camera = FakeCamera();
      await _openScanner(tester);
      await scan(tester, '39807187654321');
      expect(fieldText(tester, l10n.fieldTag), '87654321');
      expect(fieldText(tester, l10n.fieldInzh), 'KZL187654321');
    });

    testWidgets(
      'a number from another section is not of the animal begun here',
      (tester) async {
        final farm = await open(tester, l10n.tabAdd);
        await type(tester, l10n.fieldTag, '0500');
        await type(tester, l10n.fieldMother, '0412');
        await openTab(tester, l10n.tabHerd);
        await _openScanner(tester);
        await scan(tester, _new.bar);
        await pressText(tester, l10n.emptyAddOne);
        expect(fieldText(tester, l10n.fieldTag), _new.serial);
        expect(fieldText(tester, l10n.fieldMother), '');
        await press(tester, find.widgetWithText(OutlinedButton, l10n.tabToday));
        await pressText(tester, l10n.save);
        final sheep = await farm.animal(_new.serial);
        expect((sheep.inzh, sheep.motherTag), (_new.inzh, null));
      },
    );
  });

  testWidgets('«Поставили бирку» gets the number and the tag', (tester) async {
    final farm = await open(tester, l10n.tabHerd);
    await press(tester, find.textContaining('№ 0412/1 · '));
    await pressText(tester, l10n.tagPlaced);
    await _openScanner(tester);
    await scan(tester, _cow.bar);
    expect(find.byType(TagScreen), findsOneWidget);
    expect(find.text(l10n.errorInzhTaken(_cow.tag)), findsOneWidget);
    // That was the tag of the mother.
    camera = FakeCamera();
    await _openScanner(tester);
    await scan(tester, '39807187654321');
    expect(fieldText(tester, l10n.fieldNewTag), '87654321');
    expect(fieldText(tester, l10n.fieldInzh), 'KZL187654321');
    await pressText(tester, l10n.save);
    expect((await farm.animal('87654321')).inzh, 'KZL187654321');
  });

  testWidgets('«Отметить подряд» gets the animal, and a person marks it', (
    tester,
  ) async {
    final farm = await _farm();
    // Another one with the same tag.
    await farm.addAnimal(_cow.tag, sex: Sex.male);
    await open(tester, l10n.tabHerd, farm: farm);
    GoRouter.of(tester.element(find.byType(HerdScreen))).go(Routes.markLeft);
    await tester.pumpAndSettle();
    await pressText(tester, l10n.leftReason(LeftReason.died.code));
    await _openScanner(tester);
    await scan(tester, _cow.bar);
    expect(fieldText(tester, l10n.fieldTag), _cow.tag);
    expect(find.text(l10n.scanSeveral), findsNothing);
    expect(await now(farm.animals.watchLeft()), isEmpty);
    await pressText(tester, l10n.leaveSubmit);
    final left = await now(farm.animals.watchLeft());
    expect(left.single.id, '0412-f');
  });

  group('«Заменить бирку»', () {
    Future<void> replace(WidgetTester tester, String bar) async {
      final farm = await _farm();
      await farm.addAnimal('0500', inzh: 'KZL155555555');
      await open(tester, l10n.tabHerd, farm: farm);
      await press(tester, find.textContaining('№ 0500 · '));
      await pressText(tester, l10n.tagReplace);
      expect(find.text(l10n.fieldInzh), findsNothing);
      await _openScanner(tester);
      await scan(tester, bar);
    }

    testWidgets('takes a new tag with the same number', (tester) async {
      await replace(tester, '39807155555555');
      expect(fieldText(tester, l10n.fieldNewTag), '55555555');
      expect(find.text(l10n.fieldInzh), findsNothing);
    });

    testWidgets('does not take the tag of a neighbour', (tester) async {
      await replace(tester, _cow.bar);
      expect(find.text(l10n.errorInzhTaken(_cow.tag)), findsOneWidget);
      await pressText(tester, l10n.save);
      expect(find.byType(TagScreen), findsOneWidget);
    });

    testWidgets('says that the card has another number', (tester) async {
      await replace(tester, '39807187654321');
      expect(fieldText(tester, l10n.fieldInzh), 'KZL187654321');
      expect(find.text(l10n.errorInzhOther('KZL155555555')), findsOneWidget);
      // It was a neighbour. Now the right one.
      camera = FakeCamera();
      await _openScanner(tester);
      await scan(tester, '39807155555555');
      expect(fieldText(tester, l10n.fieldNewTag), '55555555');
      expect(find.text(l10n.fieldInzh), findsNothing);
      await pressText(tester, l10n.save);
      expect(find.byType(TagScreen), findsNothing);
    });

    testWidgets('the tag goes away together with its number', (tester) async {
      await replace(tester, '39807155555555');
      camera = FakeCamera();
      await _openScanner(tester);
      await scan(tester, '39807187654321');
      expect(fieldText(tester, l10n.fieldNewTag), '87654321');
      expect(fieldText(tester, l10n.fieldInzh), 'KZL187654321');
    });
  });

  group('the camera', () {
    testWidgets('is off while the app is not on the screen', (tester) async {
      await open(tester, l10n.tabHerd);
      await _openScanner(tester);
      expect(camera.isRunning, isTrue);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(camera.isRunning, isFalse);
      // Meanwhile the person has allowed the camera, or taken it back.
      camera.result = CameraState.noAccess;
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(find.text(l10n.cameraNoAccess), findsOneWidget);
    });

    // Safari can have the same page twice in a row.
    for (final page in [Routes.today, Routes.herd]) {
      testWidgets('is off when a browser goes back to $page', (tester) async {
        await open(tester, l10n.tabHerd);
        await _openScanner(tester);
        await tester.binding.handlePushRoute(page);
        await tester.pumpAndSettle();
        expect(find.byType(ScanScreen), findsNothing);
        expect(camera.isDisposed, isTrue);
        // As in the installed app, only the scanner is closed.
        expect(find.byType(HerdScreen), findsOneWidget);
      });
    }

    testWidgets('a browser goes back to all the pages under it', (
      tester,
    ) async {
      await open(tester, l10n.tabHerd);
      GoRouter.of(tester.element(find.byType(HerdScreen))).go(Routes.markLeft);
      await tester.pumpAndSettle();
      unawaited(
        GoRouter.of(tester.element(find.byType(MarkLeftScreen)))
            .push(Routes.animal('0412-f')),
      );
      await tester.pumpAndSettle();
      await pressText(tester, l10n.tagReplace);
      await type(tester, l10n.fieldNewTag, '0777');
      await _openScanner(tester);
      await tester.binding.handlePushRoute(Routes.today);
      await tester.pumpAndSettle();
      expect(find.byType(ScanScreen), findsNothing);
      expect(fieldText(tester, l10n.fieldNewTag), '0777');
      for (var i = 0; i < 2; i++) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(find.byType(MarkLeftScreen), findsOneWidget);
    });

    testWidgets('is off after the back button of the phone', (tester) async {
      await open(tester, l10n.tabHerd);
      await _openScanner(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ScanScreen), findsNothing);
      expect(find.byType(HerdScreen), findsOneWidget);
      expect(camera.isDisposed, isTrue);
    });

    testWidgets('does not choose twice', (tester) async {
      await open(tester, l10n.tabHerd);
      await _openScanner(tester);
      camera.scan(_cow.bar);
      await tester.pump();
      // The scanner is on its way out.
      camera.scan(_new.bar);
      camera.scan(_cow.bar);
      await tester.pumpAndSettle();
      expect(find.byType(AnimalScreen), findsOneWidget);
    });

    testWidgets('does not disturb the one who types', (tester) async {
      await open(tester, l10n.tabHerd);
      await _openScanner(tester);
      await type(tester, l10n.scanByHand, '04');
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pump();
      await scan(tester, _cow.bar);
      expect(fieldText(tester, l10n.scanByHand), '04');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await scan(tester, _cow.bar);
      expect(find.byType(AnimalScreen), findsOneWidget);
    });
  });

  group('the next tag does not take the place', () {
    testWidgets('of a list to choose from', (tester) async {
      final farm = await _farm();
      await farm.addAnimal('0999', sex: Sex.male, inzh: _cow.inzh);
      await farm.addAnimal('0500', inzh: 'KZL155555555');
      await open(tester, l10n.tabHerd, farm: farm);
      await _openScanner(tester);
      await scan(tester, _cow.bar);
      await scan(tester, '39807155555555');
      expect(find.text(l10n.scanSeveral), findsOneWidget);
      await type(tester, l10n.scanByHand, '');
      await scan(tester, '39807155555555');
      expect(
        tester.widget<AnimalScreen>(find.byType(AnimalScreen)).id,
        '0500-f',
      );
    });

    testWidgets('of a typed number', (tester) async {
      await open(tester, l10n.tabAdd);
      await _openScanner(tester);
      await type(tester, l10n.scanByHand, '0777');
      await scan(tester, _new.bar);
      await press(tester, find.byIcon(Icons.check));
      expect(fieldText(tester, l10n.fieldTag), '0777');
    });

    testWidgets('but it does after an unknown one', (tester) async {
      await open(tester, l10n.tabHerd);
      await _openScanner(tester);
      await scan(tester, _new.bar);
      expect(find.text(l10n.scanNotFound), findsOneWidget);
      // Not while the person reaches for the button.
      await scan(tester, '39807287650000');
      expect(fieldText(tester, l10n.scanByHand), _new.inzh);
      await tester.pump(const Duration(seconds: 3));
      await scan(tester, _cow.bar);
      expect(find.byType(AnimalScreen), findsOneWidget);
    });
  });

  testWidgets('an animal that left is not added again', (tester) async {
    final farm = await _farm();
    // Its tag is all that was written down of its number.
    await farm.addAnimal(_new.serial, species: Species.sheep);
    await farm.animals.leave(
      '${_new.serial}-f',
      date: day('2026-12-01'),
      reason: LeftReason.lost,
    );
    await open(tester, l10n.tabWeigh, farm: farm);
    await _openScanner(tester);
    await scan(tester, _new.bar);
    expect(find.text(l10n.scanNotFound), findsOneWidget);
    await press(tester, find.byType(LeftRow));
    expect(find.byType(ScanScreen), findsNothing);
    expect(
      tester.widget<AnimalScreen>(find.byType(AnimalScreen)).id,
      '${_new.serial}-f',
    );
  });

  testWidgets('the badge above opens the refused changes', (tester) async {
    final farm = await open(tester, l10n.tabHerd);
    farm.sync.status = const SyncStatus(phase: SyncPhase.saved, failed: 2);
    await tester.pumpAndSettle();
    await _openScanner(tester);
    await press(tester, find.byType(SyncBadge).hitTestable());
    expect(find.byType(ScanScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('the light is turned on and off', (tester) async {
    await open(tester, l10n.tabHerd);
    await _openScanner(tester);
    await pressText(tester, l10n.scanLight);
    expect(camera.light.value, isTrue);
    expect(find.byIcon(Icons.flashlight_on), findsOneWidget);
    await pressText(tester, l10n.scanLight);
    expect(camera.light.value, isFalse);
  });

  testWidgets('the button of the light stays on a phone without it', (
    tester,
  ) async {
    camera = FakeCamera(hasLight: false);
    await open(tester, l10n.tabHerd);
    await _openScanner(tester);
    expect(
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text(l10n.scanLight),
              matching: find.bySubtype<ButtonStyleButton>(),
            ),
          )
          .enabled,
      isFalse,
    );
  });

  group('a typed number', () {
    testWidgets('is not wrong until it is complete', (tester) async {
      await open(tester, l10n.tabHerd);
      await _openScanner(tester);
      for (final (text, isUnknown) in [
        ('9', false),
        ('041', false),
        ('0412/', false),
        ('0419', true),
        ('KZL1', false),
        // Not a tag that somebody would add.
        ('KZL2', false),
        // Printed large on the tag.
        ('1234567', false),
        ('1234568', true),
        // The digits under the bar code.
        ('39807112', false),
      ]) {
        await type(tester, l10n.scanByHand, text);
        expect(
          find.text(l10n.scanNotFound),
          isUnknown ? findsOneWidget : findsNothing,
          reason: text,
        );
      }
      await type(tester, l10n.scanByHand, '9');
      await press(tester, find.byIcon(Icons.check));
      expect(find.text(l10n.scanNotFound), findsOneWidget);
    });

    for (final tab in [l10n.tabHerd, l10n.tabAdd]) {
      testWidgets('without one of its digits is not taken in «$tab»', (
        tester,
      ) async {
        await open(tester, tab);
        await _openScanner(tester);
        for (final text in ['398 07 1 1234567', 'KZL11234567']) {
          await type(tester, l10n.scanByHand, text);
          expect(find.text(l10n.errorInzh), findsNothing);
          await press(tester, find.byIcon(Icons.check));
          expect(find.text(l10n.errorInzh), findsOneWidget, reason: text);
          expect(find.text(l10n.emptyAddOne), findsNothing);
        }
        await type(tester, l10n.scanByHand, 'KZL112345678');
        expect(find.text(l10n.errorInzh), findsNothing);
        await press(tester, find.byIcon(Icons.check));
        expect(find.byType(ScanScreen), findsNothing);
      });
    }

    testWidgets('leads to what is above the keyboard', (tester) async {
      final farm = await _farm();
      await farm.addAnimal('0500');
      await farm.addAnimal('0500', sex: Sex.male);
      await open(tester, l10n.tabHerd, farm: farm);
      await _openScanner(tester);
      final view = tester.view;
      view.physicalSize = const Size(393, 659) * view.devicePixelRatio;
      view.viewInsets = FakeViewPadding(bottom: 290 * view.devicePixelRatio);
      await type(tester, l10n.scanByHand, '9');
      await press(tester, find.byIcon(Icons.check));
      expect(find.text(l10n.emptyAddOne).hitTestable(), findsOneWidget);
      await type(tester, l10n.scanByHand, '0500');
      await press(tester, find.byIcon(Icons.check));
      expect(find.byType(AnimalRow).hitTestable(), findsNWidgets(2));
    });

    testWidgets('can be the digits under the bar code', (tester) async {
      await open(tester, l10n.tabHerd);
      await _openScanner(tester);
      await type(tester, l10n.scanByHand, '398 07 1 12345678');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byType(AnimalScreen), findsOneWidget);
    });
  });
}
