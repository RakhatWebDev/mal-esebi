import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app/data/export/phone_files.dart';
import 'package:app/data/export/spreadsheet.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';
import 'choose_list.dart';

void main() {
  final l10n = texts('ru');
  late FakeFarm farm;
  late ListFiles files;
  setUp(() {
    farm = FakeFarm(now: () => noon);
    files = ListFiles();
  });

  final submit = find.widgetWithText(FilledButton, l10n.importSubmit);

  /// The button over a column of the table.
  Finder columnButton(int column) => find.descendant(
    of: find.byKey(ValueKey(('column', column))),
    matching: find.byType(InkWell),
  );
  Finder inColumn(int column, String text) =>
      find.descendant(of: columnButton(column), matching: find.text(text));

  Future<void> setColumn(WidgetTester tester, int column, String field) async {
    await press(tester, columnButton(column));
    await press(
      tester,
      find.descendant(of: find.byType(Dialog), matching: find.text(field)),
    );
  }

  final list = csvFile([
    ['ИНЖ', 'Бирка', 'Кличка', 'Пол', 'Вид', 'Дата рождения', 'Мать'],
    [null, '0412/1', null, 'бычок', 'КРС', '20.12.2026', '0412'],
    ['KZL112345678', '0412', 'Зорька', 'корова', 'КРС', '2020', null],
    [null, '0500', null, 'корова', 'КРС', null, null],
    [null, '0007', null, 'корова', 'КРС', null, null],
    [null, '0501', null, '?', 'КРС', null, null],
    [null, null, null, 'корова', 'КРС', null, null],
    [null, '9', 'Седьмая', 'овцематка', 'овца', '01.02.2024', null],
  ]);

  testWidgets('loads the herd from a list', (tester) async {
    await farm.addAnimal('0500', born: null);
    final sold = await farm.addAnimal('0007', born: null);
    await farm.animals.leave(
      sold,
      date: day('2026-12-01'),
      reason: LeftReason.sold,
    );
    await tester.openImport(files, farm: farm);
    expect(find.text(l10n.importHint), findsOneWidget);
    expect(submit, findsNothing);

    await tester.chooseList(files, list);
    expect(find.text(l10n.importColumns), findsOneWidget);
    for (final (column, field) in [
      'inzh',
      'tag',
      'other',
      'sex',
      'species',
      'birth_date',
      'mother_tag',
    ].indexed) {
      expect(inColumn(column, l10n.importColumn(field)), findsOneWidget);
    }
    // The first five rows, as in the file.
    expect(find.text('Кличка'), findsOneWidget);
    expect(find.text('Зорька'), findsOneWidget);
    expect(find.text('20.12.2026'), findsOneWidget);
    expect(find.text('Седьмая'), findsNothing);

    expect(find.text(l10n.importNew(3)), findsOneWidget);
    expect(find.text(l10n.importSame(1)), findsOneWidget);
    expect(find.text(l10n.importLeft(1)), findsOneWidget);
    expect(find.text(l10n.importErrors(2)), findsOneWidget);
    expect(find.textContaining('Дополнить'), findsNothing);
    await tester.ensureVisible(submit);
    await tester.scrollUntilVisible(
      find.text(l10n.importRowError('noNumber', 7)),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(l10n.importRowError('noSex', 6)), findsOneWidget);
    expect(find.text(l10n.importErrorsHint), findsOneWidget);
    // Nothing is written before the person agrees.
    expect(await farm.herd, hasLength(1));

    await press(tester, submit);
    await tester.settleWork();
    expect(find.text(l10n.doneImported(3, 0)), findsOneWidget);
    // The herd is open.
    expect(find.text(l10n.importTitle), findsNothing);
    expect(find.textContaining('№ 0412/1 ·'), findsOneWidget);
    expect(await farm.herd, hasLength(4));
    final calf = await farm.animal('0412/1');
    expect((calf.motherTag, calf.birthDate), ('0412', day('2026-12-20')));
    final cow = await farm.animal('0412');
    expect((cow.inzh, cow.birthApprox), ('KZL112345678', true));

    // The same file once more.
    await openTab(tester, l10n.tabAdd);
    await pressText(tester, l10n.importTitle);
    await tester.chooseList(files, list);
    expect(find.text(l10n.importSame(4)), findsOneWidget);
    expect(find.text(l10n.importErrors(2)), findsOneWidget);
    expect(submit, findsNothing);
  });

  testWidgets('says when there is nothing new', (tester) async {
    await farm.addAnimal('0412', born: null);
    await tester.openImport(files, farm: farm);
    await tester.chooseList(
      files,
      csvFile([
        ['Бирка', 'Пол', 'Вид'],
        ['0412', 'корова', 'КРС'],
      ]),
    );
    expect(find.text(l10n.importNothing), findsOneWidget);
    expect(find.text(l10n.importSame(1)), findsNothing);
    expect(submit, findsNothing);
  });

  testWidgets('completes the cards', (tester) async {
    await farm.addAnimal('0412', born: '2020-06-01', approx: true);
    await tester.openImport(files, farm: farm);
    await tester.chooseList(
      files,
      csvFile([
        ['Бирка', 'Пол', 'Вид', 'Дата рождения'],
        ['0412', 'корова', 'КРС', '01.04.2020'],
      ]),
    );
    expect(find.text(l10n.importUpdate(1)), findsOneWidget);
    await press(tester, submit);
    await tester.settleWork();
    expect(find.text(l10n.doneImported(0, 1)), findsOneWidget);
    expect((await farm.animal('0412')).birthDate, day('2020-04-01'));
  });

  testWidgets('a person says what is in the columns', (tester) async {
    await tester.openImport(files, farm: farm);
    await tester.chooseList(
      files,
      csvFile([
        ['Кто', 'Какая', 'Сколько'],
        ['0412', 'корова', '7'],
        ['0413', 'корова', '7'],
      ]),
    );
    expect(find.text(l10n.errorImportNumber), findsOneWidget);
    expect(find.text(l10n.errorImportSex), findsNothing);
    expect(submit, findsNothing);

    // The wrong one first.
    await setColumn(tester, 2, l10n.importColumn('tag'));
    expect(find.text(l10n.errorImportNumber), findsNothing);
    expect(find.text(l10n.errorImportSex), findsOneWidget);
    await setColumn(tester, 0, l10n.importColumn('tag'));
    expect(inColumn(0, l10n.importColumn('tag')), findsOneWidget);
    expect(inColumn(2, l10n.importColumn('other')), findsOneWidget);
    await setColumn(tester, 1, l10n.importColumn('sex'));
    expect(find.text(l10n.errorImportSex), findsNothing);

    // Closing the list of names changes nothing.
    await press(tester, columnButton(1));
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(inColumn(1, l10n.importColumn('sex')), findsOneWidget);

    // The species is chosen for the whole file, and nobody guesses it.
    expect(find.text(l10n.importSpecies), findsOneWidget);
    expect(submit, findsNothing);
    await pressText(tester, l10n.species('sheep'));
    expect(find.text(l10n.importNew(2)), findsOneWidget);
    await press(tester, submit);
    await tester.settleWork();
    expect((await farm.animal('0413')).species, Species.sheep);
  });

  testWidgets('a screen reader finds every cell in its place', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.openImport(files, farm: farm);
    await tester.chooseList(files, list);
    for (final text in ['KZL112345678', '0412/1', 'Кличка', 'бычок']) {
      SemanticsNode? node = tester.getSemantics(find.text(text));
      var place = node.rect;
      for (; node != null; node = node.parent) {
        final transform = node.transform;
        if (transform != null) {
          place = MatrixUtils.transformRect(transform, place);
        }
      }
      final ratio = tester.view.devicePixelRatio;
      final told = Rect.fromLTRB(
        place.left / ratio,
        place.top / ratio,
        place.right / ratio,
        place.bottom / ratio,
      ).inflate(0.5);
      final seen = tester.getRect(find.text(text));
      expect(told.contains(seen.topLeft), isTrue, reason: '$text: $told $seen');
      expect(told.contains(seen.bottomRight), isTrue, reason: text);
    }
    semantics.dispose();
  });

  testWidgets('a sheet of the workbook can be chosen', (tester) async {
    await tester.openImport(files, farm: farm);
    final book = File('test/data/import/files/weights_first.xlsx');
    await tester.chooseList(files, book.readAsBytesSync());
    // The first sheet has no herd.
    final sheet = find.widgetWithText(OutlinedButton, 'Коровы');
    expect(sheet, findsOneWidget);
    expect(find.text(l10n.importNew(1)), findsOneWidget);

    Future<void> choose(String from, String name) async {
      await press(tester, find.widgetWithText(OutlinedButton, from));
      await press(
        tester,
        find.descendant(of: find.byType(Dialog), matching: find.text(name)),
      );
    }

    await choose('Коровы', 'Овцы');
    expect(sheet, findsNothing);
    expect(inColumn(2, l10n.importColumn('species')), findsNothing);
    expect(submit, findsNothing);
    await pressText(tester, l10n.species('sheep'));
    expect(find.text(l10n.importNew(2)), findsOneWidget);

    // The species was only about that sheet.
    await choose('Овцы', 'Коровы');
    expect(find.text(l10n.importNew(1)), findsOneWidget);
    await choose('Коровы', 'Овцы');
    expect(submit, findsNothing);
    await pressText(tester, l10n.species('sheep'));
    await press(tester, submit);
    await tester.settleWork();
    final herd = await farm.herd;
    expect(
      {for (final a in herd) a.tag: a.species},
      {'77': Species.sheep, '78': Species.sheep},
    );
  });

  testWidgets('a file that is not a list', (tester) async {
    await tester.openImport(files, farm: farm);
    for (final file in [
      utf8.encode('PK\u0003\u0004 a picture'),
      csvFile([]),
      // Only the names of the columns.
      csvFile([
        ['Бирка', 'Пол'],
      ]),
    ]) {
      await tester.chooseList(files, list);
      expect(find.text(l10n.errorImportFile), findsNothing);
      await tester.chooseList(files, file);
      expect(find.text(l10n.errorImportFile), findsOneWidget);
      expect(find.text(l10n.importColumns), findsNothing);
    }
    // Nothing chosen: the list stays.
    await tester.chooseList(files, list);
    await tester.chooseList(files, null);
    expect(find.text(l10n.importColumns), findsOneWidget);

    files.problem = StateError('not downloaded yet');
    await tester.chooseList(files, list);
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.errorImportFile), findsOneWidget);
  });

  final long = csvFile([
    ['Номер', 'Ушной №', 'Пол', 'Вид'],
    for (var i = 1; i <= 1000; i++) ['$i', 'A-${5000 + i}', 'корова', 'КРС'],
  ]);

  testWidgets('shows the progress and goes on after a failure', (tester) async {
    final slow = _SlowFarm(now: () => noon);
    await tester.openImport(files, farm: slow);
    await tester.chooseList(files, long);
    expect(find.text(l10n.importNew(1000)), findsOneWidget);
    // «Номер» only counts the rows.
    await setColumn(tester, 1, l10n.importColumn('tag'));
    await press(tester, submit);
    expect(find.text(l10n.importProgress(0, 1000)), findsOneWidget);
    expect(find.text(l10n.importColumns), findsNothing);
    expect(submit, findsNothing);
    slow.animals.next();
    await tester.settleWork();
    expect(find.text(l10n.importProgress(300, 1000)), findsOneWidget);

    slow.animals.next(error: StateError('no space'));
    await tester.settleWork();
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.importStopped), findsOneWidget);

    // What the person said about the columns is not lost.
    expect(inColumn(1, l10n.importColumn('tag')), findsOneWidget);
    expect(find.text(l10n.importNew(700)), findsOneWidget);
    expect(find.text(l10n.importSame(300)), findsOneWidget);
    slow.animals.isSlow = false;
    await press(tester, submit);
    expect(find.text(l10n.importStopped), findsNothing);
    await tester.settleWork();
    expect(find.text(l10n.doneImported(700, 0)), findsOneWidget);
    final herd = await slow.herd;
    expect(herd, hasLength(1000));
    expect(herd.every((animal) => animal.tag.startsWith('A-')), isTrue);
  });

  testWidgets('remembers the columns of a file that is loaded again', (
    tester,
  ) async {
    Uint8List file(String sex) => csvFile([
      ['Номер', 'Ушной №', 'Пол', 'Вид'],
      ['1', 'A-5001', 'корова', 'КРС'],
      ['2', 'A-5002', sex, 'КРС'],
    ]);
    await tester.openImport(files, farm: farm);
    await tester.chooseList(files, file('?'));
    await setColumn(tester, 1, l10n.importColumn('tag'));
    await press(tester, submit);
    await tester.settleWork();
    expect(find.text(l10n.doneImported(1, 0)), findsOneWidget);

    // The row with an error is corrected in the file, as the screen advises.
    await openTab(tester, l10n.tabAdd);
    await pressText(tester, l10n.importTitle);
    await tester.chooseList(files, file('корова'));
    expect(inColumn(1, l10n.importColumn('tag')), findsOneWidget);
    expect(find.text(l10n.importNew(1)), findsOneWidget);
    expect(find.text(l10n.importSame(1)), findsOneWidget);

    // Another file has columns of its own.
    await tester.chooseList(
      files,
      csvFile([
        ['Номер', 'Чип', 'Пол', 'Вид'],
        ['1', '2', 'корова', 'КРС'],
      ]),
    );
    expect(inColumn(0, l10n.importColumn('tag')), findsOneWidget);
  });

  testWidgets('columns without names are remembered for the same file only', (
    tester,
  ) async {
    final cows = [
      for (var i = 0; i < 4; i++) ['База', '041$i', 'корова'],
    ];
    await tester.openImport(files, farm: farm);
    await tester.chooseList(files, csvFile(cows));
    await setColumn(tester, 1, l10n.importColumn('tag'));
    await setColumn(tester, 2, l10n.importColumn('sex'));

    // Here the first column has the tags, and the second one the mothers.
    final calves = csvFile([
      ['0901', '0410', 'тёлочка'],
      ['0902', '0411', 'бычок'],
    ]);
    await tester.chooseList(files, calves);
    expect(find.text(l10n.importColumn('tag')), findsNothing);
    expect(submit, findsNothing);

    await tester.chooseList(
      files,
      csvFile([
        ...cows,
        ['База', '0420', 'бык'],
      ]),
    );
    expect(inColumn(1, l10n.importColumn('tag')), findsOneWidget);
    expect(inColumn(2, l10n.importColumn('sex')), findsOneWidget);
  });

  testWidgets('the end does not close a form over the screen', (tester) async {
    final slow = _SlowFarm(now: () => noon);
    await pumpApp(
      tester,
      farm: slow,
      overrides: [phoneFilesProvider.overrideWithValue(files)],
    );
    await openTab(tester, l10n.tabHerd);
    await pressText(tester, l10n.importTitle);
    await tester.chooseList(files, long);
    await press(tester, submit);
    slow.animals.next();
    await tester.settleWork();

    // Meanwhile a person adds an animal, and its card opens over the loading.
    await openTab(tester, l10n.tabAdd);
    await type(tester, l10n.fieldTag, '0777');
    await pressText(tester, l10n.save);
    await tester.settleWork();
    await pressText(tester, l10n.animalEdit);
    await type(tester, l10n.fieldTag, '0778');

    slow.animals.isSlow = false;
    slow.animals.next();
    await tester.settleWork();
    expect(find.text(l10n.doneImported(1000, 0)), findsOneWidget);
    expect(find.text(l10n.editTitle), findsOneWidget);
    expect(find.text('0778'), findsOneWidget);
    await pressText(tester, l10n.save);
    await tester.settleWork();

    // There is no loading under it any more.
    await openTab(tester, l10n.tabHerd);
    expect(find.text(l10n.importTitle), findsNothing);
  });

  group('when the screen is closed', () {
    late _SlowFarm slow;

    Future<void> start(WidgetTester tester) async {
      slow = _SlowFarm(now: () => noon);
      await tester.openImport(files, farm: slow);
      await tester.chooseList(files, long);
      await press(tester, submit);
      slow.animals.next();
      await tester.settleWork();
      await pressText(tester, l10n.back);
      expect(find.text(l10n.importTitle), findsOneWidget);
    }

    testWidgets('the loading goes on and tells about its end', (tester) async {
      await start(tester);
      slow.animals.isSlow = false;
      slow.animals.next();
      await tester.settleWork();
      expect(find.text(l10n.doneImported(1000, 0)), findsOneWidget);
      expect(await slow.herd, hasLength(1000));
    });

    testWidgets('just before the end, only this one is closed', (tester) async {
      slow = _SlowFarm(now: () => noon);
      await tester.openImport(files, farm: slow);
      await tester.chooseList(files, list);
      await press(tester, submit);
      await tester.tap(find.text(l10n.back));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      slow.animals.isSlow = false;
      slow.animals.next();
      await tester.settleWork();
      await openTab(tester, l10n.tabAdd);
      expect(find.text(l10n.fieldTag), findsOneWidget);
    });

    testWidgets('a failure is not kept secret', (tester) async {
      await start(tester);
      slow.animals.next(error: StateError('no space'));
      await tester.settleWork();
      expect(tester.takeException(), isStateError);
      expect(find.text(l10n.importStopped), findsOneWidget);
      expect(await slow.herd, hasLength(300));
    });
  });

  testWidgets('a failure is told on another section too', (tester) async {
    final slow = _SlowFarm(now: () => noon);
    await tester.openImport(files, farm: slow);
    await tester.chooseList(files, list);
    await press(tester, submit);
    await openTab(tester, l10n.tabHay);
    slow.animals.next(error: StateError('no space'));
    await tester.settleWork();
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.importStopped), findsOneWidget);
  });

  testWidgets('an empty herd offers to load a list', (tester) async {
    await pumpApp(tester, farm: farm);
    await pressText(tester, l10n.importTitle);
    expect(find.text(l10n.importHint), findsOneWidget);
    expect(find.text(l10n.importChoose), findsOneWidget);
  });

  for (final language in ['ru', 'kk']) {
    for (final (size, scale) in [
      // So high that nothing is half under the bottom bar.
      (const Size(320, 1600), 1.0),
      (const Size(360, 3200), 2.0),
      (const Size(1280, 1600), 1.0),
    ]) {
      testWidgets('$language ${size.width}, text x$scale: fits', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final l10n = texts(language);
        Future<void> check() async {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        await tester.openImport(
          files,
          farm: farm,
          language: language,
          size: size,
          textScale: scale,
        );
        await check();
        await tester.chooseList(
          files,
          csvFile([
            ['Бирка', 'Пол', for (var i = 0; i < 20; i++) 'Кличка коровы $i'],
            ['0412', 'корова', for (var i = 0; i < 20; i++) 'Зорька ' * 9],
            ['0413', '?'],
          ]),
        );
        await check();
        await press(tester, columnButton(0));
        await check();
        await press(tester, find.byIcon(Icons.check));
        await pressText(tester, l10n.species('cattle'));
        await check();
        expect(find.text(l10n.importRowError('noSex', 3)), findsOneWidget);
        semantics.dispose();
      });
    }
  }
}

/// A farm whose animals are saved only when the test says so.
class _SlowFarm extends FakeFarm {
  _SlowFarm({super.now});

  @override
  late final _SlowAnimals animals = _SlowAnimals(super.animals);
}

class _SlowAnimals implements AnimalRepository {
  _SlowAnimals(this._animals);

  final AnimalRepository _animals;
  bool isSlow = true;
  var _turn = Completer<void>();

  /// Lets the next part be saved, or fail with an [error].
  void next({Object? error}) {
    final turn = _turn;
    _turn = Completer();
    error == null ? turn.complete() : turn.completeError(error);
  }

  @override
  Future<BatchResult> addBatch(List<AnimalDraft> drafts) async {
    if (isSlow) await _turn.future;
    return _animals.addBatch(drafts);
  }

  @override
  Future<String> add(AnimalDraft draft, {WeighingDraft? firstWeighing}) =>
      _animals.add(draft, firstWeighing: firstWeighing);

  @override
  Future<void> edit({required Animal from, required Animal to}) =>
      _animals.edit(from: from, to: to);

  @override
  Future<String?> avatar(String id) => _animals.avatar(id);

  @override
  Stream<Animal?> watchAnimal(String id) => _animals.watchAnimal(id);

  @override
  Stream<List<HerdEntry>> watchHerd() => _animals.watchHerd();

  @override
  Stream<List<HerdEntry>> watchLeft() => _animals.watchLeft();

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
