import 'dart:async';
import 'dart:ui';

import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/weighing_repository.dart';
import 'package:app/data/services/lidar_weigh_service.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/common/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// A phone without space for one more weighing.
class _FullPhone extends FakeFarm {
  _FullPhone() : super(now: () => noon);

  late final _full = _FullWeighings(super.weighings);

  @override
  WeighingRepository get weighings => _full;
}

class _FullWeighings implements WeighingRepository {
  _FullWeighings(this._saved);

  final WeighingRepository _saved;

  @override
  Stream<List<Weighing>> watchDay(CalendarDate day) => _saved.watchDay(day);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('Disk full');
}

/// An iPhone Pro whose camera stays open until [close] is completed.
class _CameraPhone extends FakeFarm {
  _CameraPhone() : super(now: () => noon);

  final camera = _OpenCamera();

  @override
  FakeLidarWeighService get lidar => camera;
}

class _OpenCamera extends FakeLidarWeighService {
  final close = Completer<LidarResult>();

  @override
  bool get supported => true;

  @override
  Future<LidarResult> weigh(LidarRequest request) {
    requests.add(request);
    return close.future;
  }
}

void main() {
  final l10n = texts('ru');
  final tag = l10n.fieldTag;
  final kg = l10n.fieldKg;

  Future<FakeFarm> pumpWeigh(WidgetTester tester, {FakeFarm? farm}) async {
    final data = await pumpApp(tester, farm: farm ?? await sampleFarm());
    await openTab(tester, l10n.tabWeigh);
    return data;
  }

  List<String> rows(WidgetTester tester) => [
    for (final row in tester.widgetList<AnimalRow>(find.byType(AnimalRow)))
      row.tag,
  ];

  Color? colorOf(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text)).text.style!.color;

  /// Whether nothing closed the keyboard since the log was cleared.
  bool keyboardStayed(WidgetTester tester) =>
      tester.testTextInput.isVisible &&
      tester.testTextInput.log.every((call) => call.method != 'TextInput.hide');

  group('the tag', () {
    testWidgets('shows the animal it belongs to', (tester) async {
      await pumpWeigh(tester);
      expect(find.byType(AnimalRow), findsNothing);
      await type(tester, tag, ' 0412 ');
      expect(find.text('№ 0412 · Корова'), findsOneWidget);
      expect(find.text('5 лет 2 мес · 512,5\u00a0кг'), findsOneWidget);
    });

    testWidgets('is not called unknown while it can still be completed', (
      tester,
    ) async {
      await pumpWeigh(tester);
      await type(tester, tag, '04');
      expect(find.text(l10n.errorTagUnknown('04')), findsNothing);
      await type(tester, tag, '049');
      expect(find.text(l10n.errorTagUnknown('049')), findsOneWidget);
    });

    testWidgets('on two animals shows both and saves to neither', (
      tester,
    ) async {
      final farm = await pumpWeigh(tester);
      await type(tester, tag, '0901');
      expect(find.text(l10n.todayTagConflict('0901')), findsOneWidget);
      expect(rows(tester), ['0901', '0901']);
      await type(tester, kg, '300');
      await pressText(tester, l10n.weighSave);
      expect(
        [
          for (final animal in await farm.herd)
            if (animal.tag == '0901') animal.lastWeighing,
        ],
        [null, null],
      );
    });

    testWidgets('opens the card of the found animal', (tester) async {
      await pumpWeigh(tester);
      await type(tester, tag, '0412');
      expect(tester.testTextInput.isVisible, isTrue);
      await pressText(tester, '№ 0412 · Корова');
      expect(find.byType(AnimalScreen), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
    });
  });

  group('saving', () {
    testWidgets('adds a weighing from the scales for today', (tester) async {
      final farm = await pumpWeigh(tester);
      await type(tester, tag, '0412');
      await type(tester, kg, '530,5');
      await pressText(tester, l10n.weighSave);
      final saved = (await farm.history('0412')).first;
      expect(saved.kg, 530.5);
      expect(saved.date, day('2026-12-25'));
      expect(saved.source, WeighingSource.scale);
      expect(find.text(l10n.doneWeighed('0412', '530,5')), findsOneWidget);
    });

    testWidgets('goes on to the next tag with the keyboard open', (
      tester,
    ) async {
      final farm = await pumpWeigh(tester);
      await tester.showKeyboard(field(tag));
      for (final (number, weight) in [('0412', 530.0), ('0413', 480.0)]) {
        // No tap on a field: it has the cursor already.
        tester.testTextInput.enterText(number);
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pump();
        tester.testTextInput.enterText('${weight.round()}');
        tester.testTextInput.log.clear();
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        expect((await farm.history(number)).first.kg, weight);
        expect(keyboardStayed(tester), isTrue);
        expect(fieldText(tester, tag), '');
        expect(fieldText(tester, kg), '');
      }
    });

    testWidgets('by a double tap on the button saves once and keeps the '
        'keyboard open', (tester) async {
      final farm = await pumpWeigh(tester);
      await type(tester, tag, '0412');
      await type(tester, kg, '530');
      tester.testTextInput.log.clear();
      final button = tester.getCenter(find.text(l10n.weighSave));
      for (var i = 0; i < 2; i++) {
        // A browser closes the keyboard on a tap outside of a field. Here the
        // framework does the same for a mouse.
        await tester.tapAt(button, kind: PointerDeviceKind.mouse);
        await tester.pump(const Duration(milliseconds: 80));
      }
      await tester.pumpAndSettle();
      expect(await farm.history('0412'), hasLength(2));
      expect(keyboardStayed(tester), isTrue);
      expect(tester.widget<TextField>(field(tag)).focusNode!.hasFocus, isTrue);
    });

    group('on an iPhone, where the number keyboard has no key to go on,', () {
      // With the bar that Safari puts on the keyboard.
      const keyboard = 380.0;

      void openKeyboard(WidgetTester tester) =>
          tester.view.viewInsets = const FakeViewPadding(bottom: keyboard * 2);

      void expectSeen(WidgetTester tester) {
        final button = tester.getRect(
          find.widgetWithText(FilledButton, l10n.weighSave),
        );
        expect(tester.getRect(field(kg)).top, greaterThanOrEqualTo(0));
        // Not so close to the digits that a thumb in a glove hits them.
        expect(button.bottom, lessThan(iPhonePro.height - keyboard - 8));
      }

      testWidgets('the button is seen after the tag', (tester) async {
        await pumpWeigh(tester);
        await tester.showKeyboard(field(tag));
        openKeyboard(tester);
        await type(tester, tag, '0412');
        await tester.tap(field(kg));
        await tester.pumpAndSettle();
        expectSeen(tester);
      });

      testWidgets('the button is seen when the keyboard opens', (tester) async {
        await pumpWeigh(tester);
        await type(tester, tag, '0412');
        await tester.showKeyboard(field(kg));
        await tester.pumpAndSettle();
        openKeyboard(tester);
        await tester.pumpAndSettle();
        expectSeen(tester);
      });

      testWidgets('the message about the last one does not catch the press', (
        tester,
      ) async {
        final farm = await pumpWeigh(tester);
        await tester.showKeyboard(field(tag));
        openKeyboard(tester);
        for (final number in ['0412', '0413']) {
          tester.testTextInput.enterText(number);
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pumpAndSettle();
          tester.testTextInput.enterText('530');
          await tester.pumpAndSettle();
          expectSeen(tester);
          await tester.tap(find.text(l10n.weighSave));
          await tester.pumpAndSettle();
          expect((await farm.history(number)).first.kg, 530, reason: number);
        }
      });

      testWidgets('the screen is drawn only when it changes', (tester) async {
        await pumpWeigh(tester);
        // While animals are weighed the cursor is always in a field.
        for (final name in [tag, kg]) {
          await tester.showKeyboard(field(name));
          await tester.pumpAndSettle();
          await tester.pump(const Duration(seconds: 1));
          expect(tester.binding.transientCallbackCount, 0, reason: name);
        }
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    });

    testWidgets('asks for what is missing', (tester) async {
      final farm = await pumpWeigh(tester);
      await pressText(tester, l10n.weighSave);
      expect(find.text(l10n.errorTagEmpty), findsOneWidget);
      // One at a time: a second tap on the button after a weighing was saved
      // must not fill the form with mistakes.
      expect(find.text(l10n.errorKg), findsNothing);
      // Nor may the next tag be called wrong while it is typed.
      await type(tester, tag, '04');
      expect(find.text(l10n.errorTagUnknown('04')), findsNothing);
      await pressText(tester, l10n.weighSave);
      expect(find.text(l10n.errorTagUnknown('04')), findsOneWidget);
      await type(tester, tag, '0412');
      for (final wrong in ['', '0', '1500']) {
        await type(tester, kg, wrong);
        await pressText(tester, l10n.weighSave);
        expect(find.text(l10n.errorKg), findsOneWidget, reason: wrong);
      }
      expect(await farm.history('0412'), hasLength(1));
      await type(tester, kg, '1499,9');
      expect(find.text(l10n.errorKg), findsNothing);
      await pressText(tester, l10n.weighSave);
      expect(await farm.history('0412'), hasLength(2));
      expect(find.text(l10n.errorTagEmpty), findsNothing);
    });

    testWidgets('that failed gives the numbers back', (tester) async {
      final farm = _FullPhone();
      await farm.addAnimal('1');
      await pumpWeigh(tester, farm: farm);
      await type(tester, tag, '1');
      await type(tester, kg, '530,5');
      await pressText(tester, l10n.weighSave);
      expect(tester.takeException(), isStateError);
      expect(find.text(l10n.errorUnknown), findsOneWidget);
      expect(fieldText(tester, tag), '1');
      expect(fieldText(tester, kg), '530,5');
    });

    testWidgets('can be for an earlier day, but not a later one', (
      tester,
    ) async {
      final farm = await pumpWeigh(tester);
      expect(colorOf(tester, '25.12.2026'), AppColors.accent);
      await pressText(tester, '25.12.2026');
      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.lastDate, DateTime(2026, 12, 25));
      await tester.tap(find.text('20'));
      await tester.tap(find.text('ОК'));
      await tester.pumpAndSettle();
      await type(tester, tag, '0412');
      await type(tester, kg, '530');
      await pressText(tester, l10n.weighSave);
      expect((await farm.history('0412')).first.date, day('2026-12-20'));
      // The next animal of the same notes has the same date, and it is seen
      // that this is not today.
      expect(colorOf(tester, '20.12.2026'), AppColors.warn);
    });

    testWidgets('has no keyboard over the calendar and after it', (
      tester,
    ) async {
      await pumpWeigh(tester);
      await type(tester, kg, '530');
      await pressText(tester, '25.12.2026');
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tap(find.text('ОК'));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      expect(fieldText(tester, kg), '530');
    });

    testWidgets('after midnight is for the new day', (tester) async {
      await pumpWeigh(tester);
      await tester.pump(const Duration(hours: 13));
      await tester.pumpAndSettle();
      expect(find.text('26.12.2026'), findsOneWidget);
    });
  });

  group('weighed today', () {
    testWidgets('has the last one first, with the gain', (tester) async {
      var now = noon;
      final farm = FakeFarm(now: () => now);
      await farm.addAnimal('1', weighed: scale('2026-12-05', 500));
      await farm.addAnimal('2', weighed: scale('2026-12-05', 400));
      await farm.addAnimal('3', weighed: scale('2026-12-24', 400));
      await farm.addAnimal('4');
      await pumpWeigh(tester, farm: farm);
      expect(find.text(l10n.weighedToday(0)), findsNothing);

      for (final (number, weight) in [
        ('1', '512,5'),
        ('2', '390'),
        ('4', '300'),
      ]) {
        now = now.add(const Duration(minutes: 1));
        await type(tester, tag, number);
        await type(tester, kg, weight);
        await pressText(tester, l10n.weighSave);
      }

      expect(find.text(l10n.weighedToday(3)), findsOneWidget);
      expect(rows(tester), ['4', '2', '1']);
      expect(find.text('300\u00a0кг'), findsOneWidget);
      expect(
        find.text('512,5\u00a0кг · +12,5 кг за 20 дн. · 0,6 кг в день'),
        findsOneWidget,
      );
      expect(
        find.text('390\u00a0кг · −10 кг за 20 дн. · −0,5 кг в день'),
        findsOneWidget,
      );
    });

    testWidgets('does not shake when it is scrolled back', (tester) async {
      final farm = FakeFarm(now: () => noon);
      for (var i = 100; i < 140; i++) {
        final id = await farm.addAnimal(
          '$i',
          weighed: scale('2026-12-05', 500),
        );
        await farm.weighings.add(id, scale('2026-12-25', 512.5));
      }
      await pumpWeigh(tester, farm: farm);
      final page = tester.state<ScrollableState>(
        find
            .ancestor(
              of: find.byType(AnimalRow).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      for (final offset in [600.0, 1200.0, 1800.0, 2400.0]) {
        page.position.jumpTo(offset);
        await tester.pumpAndSettle();
      }
      page.position.jumpTo(1200);
      await tester.pump();
      final middle = rows(tester)[5];
      Offset place() => tester.getTopLeft(
        find.byWidgetPredicate((row) => row is AnimalRow && row.tag == middle),
      );
      final before = place();
      await tester.pumpAndSettle();
      expect(place(), before);
    });
  });

  group('by photo', () {
    const weight = LidarWeight(
      kg: 410,
      kgLow: 370,
      kgHigh: 450,
      measurements: Measurements(
        distanceM: 3,
        angleDeg: 5,
        depthValidRatio: 0.9,
        framesUsed: 8,
        quality: 0.8,
      ),
      modelVersion: 'v1',
      photoPath: 'photo.jpg',
      photoWidth: 1,
      photoHeight: 1,
    );

    Future<FakeFarm> pumpLidar(WidgetTester tester, LidarResult result) async {
      final farm = await sampleFarm();
      farm.lidar
        ..supported = true
        ..result = result;
      return pumpWeigh(tester, farm: farm);
    }

    testWidgets('is offered only where it works', (tester) async {
      await pumpWeigh(tester);
      expect(find.text(l10n.weighByPhoto), findsNothing);
      expect(find.text(l10n.weighPhotoHint), findsOneWidget);
    });

    testWidgets('is not offered for a sheep', (tester) async {
      await pumpLidar(tester, weight);
      await type(tester, tag, '0120');
      expect(find.text(l10n.weighByPhoto), findsNothing);
      await type(tester, tag, '0412');
      expect(find.text(l10n.weighByPhoto), findsOneWidget);
    });

    testWidgets('needs an animal first', (tester) async {
      final farm = await pumpLidar(tester, weight);
      expect(find.text(l10n.weighPhotoHint), findsNothing);
      await pressText(tester, l10n.weighByPhoto);
      expect(find.text(l10n.errorTagEmpty), findsOneWidget);
      expect(farm.lidar.requests, isEmpty);
    });

    testWidgets('saves the weight with its range', (tester) async {
      final farm = await pumpLidar(tester, weight);
      await type(tester, tag, '0412');
      await pressText(tester, l10n.weighByPhoto);
      expect(farm.lidar.requests.single.sex, Sex.female);
      expect(farm.lidar.requests.single.ageMonths, 62);
      final saved = (await farm.history('0412')).first;
      expect((saved.kg, saved.kgLow, saved.kgHigh), (410, 370, 450));
      expect(saved.source, WeighingSource.photo);
      expect(saved.modelVersion, 'v1');
      expect(
        find.textContaining('410\u00a0кг (370–450\u00a0кг), по фото'),
        findsOneWidget,
      );
      // The message at the bottom has no room for the range.
      expect(find.text(l10n.doneSaved), findsOneWidget);
      expect(find.text(l10n.doneWeighed('0412', '410')), findsNothing);
    });

    testWidgets('opens the camera once for a double tap', (tester) async {
      final farm = _CameraPhone();
      await farm.addAnimal('1');
      await pumpWeigh(tester, farm: farm);
      await type(tester, tag, '1');
      await pressText(tester, l10n.weighByPhoto);
      await pressText(tester, l10n.weighByPhoto);
      farm.camera.close.complete(weight);
      await tester.pumpAndSettle();
      expect(farm.lidar.requests, hasLength(1));
      expect(await farm.history('1'), hasLength(1));
    });

    testWidgets('does not send an unknown age', (tester) async {
      final farm = await pumpLidar(tester, const LidarCancelled());
      await farm.addAnimal('0777', born: null);
      await type(tester, tag, '0777');
      await pressText(tester, l10n.weighByPhoto);
      expect(farm.lidar.requests.single.ageMonths, isNull);
      expect(await farm.history('0777'), isEmpty);
      expect(fieldText(tester, tag), '0777');
    });

    testWidgets('gives the reason of a refusal and no weight', (tester) async {
      final farm = await pumpLidar(
        tester,
        const LidarRefusal(RefusalReason.tooFar),
      );
      await type(tester, tag, '0412');
      await pressText(tester, l10n.weighByPhoto);
      expect(find.text(l10n.cameraRefused('tooFar')), findsOneWidget);
      expect(await farm.history('0412'), hasLength(1));
    });
  });

  testWidgets('an empty herd invites to add an animal', (tester) async {
    await pumpWeigh(tester, farm: FakeFarm(now: () => noon));
    expect(find.text(l10n.emptyTitle), findsOneWidget);
    expect(find.text(l10n.weighSave), findsNothing);
  });

  testWidgets('the calendar is in Kazakh too', (tester) async {
    await pumpApp(tester, farm: await sampleFarm(), language: 'kk');
    await openTab(tester, texts('kk').tabWeigh);
    await pressText(tester, '25.12.2026');
    expect(find.textContaining('желтоқсан'), findsWidgets);
  });

  for (final language in ['ru', 'kk']) {
    testWidgets('$language: fits a small phone with large text', (
      tester,
    ) async {
      final l10n = texts(language);
      final farm = await sampleFarm();
      farm.lidar.supported = true;
      await pumpApp(
        tester,
        farm: farm,
        language: language,
        size: const Size(320, 568),
        textScale: 2,
      );
      await openTab(tester, l10n.tabWeigh);
      await pressText(tester, l10n.weighSave);
      await type(tester, l10n.fieldTag, '0412');
      expect(find.byType(AnimalRow), findsOneWidget);
    });
  }
}
