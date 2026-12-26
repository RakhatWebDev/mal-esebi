import 'package:app/data/export/spreadsheet.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/import/herd_list_columns.dart';
import 'package:app/data/import/herd_list_file.dart';
import 'package:app/data/import/herd_list_loader.dart';
import 'package:app/data/import/herd_list_plan.dart';
import 'package:app/data/local/local_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/settings/export_table.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

import '../../domain/helpers.dart' show day, settings, today;

/// From a file to the cards, on the farm in memory and in the database.
void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  _tests('in memory', (now) async => FakeFarm(now: now).animals);
  _tests('in the database', (now) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final farm = await LocalFarm.open(db, farmName: 'Ферма', now: now);
    return farm.animals;
  });
}

void _tests(
  String name,
  Future<AnimalRepository> Function(DateTime Function() now) open,
) => group(name, () {
  late AnimalRepository animals;
  late DateTime now;
  Future<AnimalRepository> empty() {
    now = DateTime.utc(2026, 12, 25, 6);
    return open(() => now = now.add(const Duration(milliseconds: 1)));
  }

  setUp(() async => animals = await empty());

  Future<Map<String, HerdEntry>> herd() async => {
    for (final animal in await animals.watchHerd().first) animal.tag: animal,
  };

  Future<HerdListPlan> plan(ListSheet sheet) async => planHerdList(
    findColumns(sheet.rows),
    herd: await animals.watchHerd().first,
    left: await animals.watchLeft().first,
    species: null,
    today: today,
  );

  (int, int, int, int, int) counts(HerdListPlan plan) => (
    plan.added.length,
    plan.completed.length,
    plan.same,
    plan.left,
    plan.errors.length,
  );

  /// Calves above their mothers, as in a list from new to old. The columns are
  /// in an order of their own and between them there are others.
  List<List<Object?>> list({bool full = true}) => [
    ['Ветеринарный список'],
    ['№', 'Порода', 'Пол', 'Мать', 'Инв. №', 'ИНЖ', 'Дата рожд.', 'Вид скота'],
    for (var i = 1000; i > 0; i--) ...[
      [
        1001 - i,
        'казахская белоголовая',
        i.isEven ? 'тёлка' : 'бык',
        if (full && i > 500) 'KZL1${10000000 + (i - 500) * 2}' else null,
        '$i'.padLeft(4, '0'),
        if (full) 'KZL1${10000000 + i}' else null,
        if (full) day('2020-01-01').addDays(i) else null,
        'КРС',
      ],
      if (i % 100 == 0) [null, null, null, null, null, null, null, null],
    ],
  ];

  Future<ListSheet> sheetOf(List<List<Object?>> rows) async =>
      (await readHerdList(xlsxFile(rows, sheet: 'Стадо'))).single;

  test('a thousand animals, once', () async {
    final sheet = await sheetOf(list());
    final first = await plan(sheet);
    expect(counts(first), (1000, 0, 0, 0, 0));

    final progress = <int>[];
    expect(await loadHerdList(animals, first, onProgress: progress.add), (
      added: 1000,
      updated: 0,
    ));
    expect(progress, [300, 600, 900, 1000]);

    final cards = await herd();
    expect(cards, hasLength(1000));
    final calf = cards['0501']!;
    expect(
      (calf.inzh, calf.sex, calf.species, calf.birthDate, calf.motherTag),
      (
        'KZL110000501',
        Sex.male,
        Species.cattle,
        day('2020-01-01').addDays(501),
        '0002',
      ),
    );
    // Those mothers are not in the list.
    expect(cards['1000']!.motherTag, '1000');

    // The same file again.
    expect(counts(await plan(sheet)), (0, 0, 1000, 0, 0));
  });

  test('goes on after it was interrupted', () async {
    final sheet = await sheetOf(list());
    final broken = _BreaksAfter(animals, calls: 2);
    await expectLater(
      loadHerdList(broken, await plan(sheet)),
      throwsStateError,
    );
    expect(await herd(), hasLength(600));

    final rest = await plan(sheet);
    expect(counts(rest), (400, 0, 600, 0, 0));
    expect(await loadHerdList(animals, rest), (added: 400, updated: 0));
    expect(await herd(), hasLength(1000));
    expect(counts(await plan(sheet)), (0, 0, 1000, 0, 0));
  });

  test('a fuller list completes the cards', () async {
    await loadHerdList(animals, await plan(await sheetOf(list(full: false))));
    final sheet = await sheetOf(list());
    final fuller = await plan(sheet);
    expect(counts(fuller), (0, 1000, 0, 0, 0));
    final progress = <int>[];
    expect(await loadHerdList(animals, fuller, onProgress: progress.add), (
      added: 0,
      updated: 1000,
    ));
    expect(progress, [300, 600, 900, 1000]);
    expect((await herd())['0501']!.motherTag, '0002');
    expect(counts(await plan(sheet)), (0, 0, 1000, 0, 0));
  });

  test('an example gives its tag to a real animal', () async {
    for (final tag in ['0001', '9001']) {
      await animals.add(
        AnimalDraft(
          tag: tag,
          species: Species.sheep,
          sex: Sex.male,
          isExample: true,
        ),
      );
    }
    final found = await plan(await sheetOf(list()));
    expect(counts(found), (1000, 0, 0, 0, 0));
    expect((await loadHerdList(animals, found)).added, 1000);
    final cards = await herd();
    expect(cards, hasLength(1001));
    expect(cards['0001']!.isExample, isFalse);
    expect(cards['9001']!.isExample, isTrue);
  });

  for (final language in ['ru', 'kk']) {
    test('the table for Excel can be loaded: $language', () async {
      final l10n = lookupAppLocalizations(Locale(language));
      final cow = AnimalDraft(
        tag: '0412',
        species: Species.cattle,
        sex: Sex.female,
        birthDate: day('2020-07-02'),
        birthApprox: true,
        inzh: 'KZL112345678',
        motherTag: 'Бурёнка; "старая"',
        sireNo: '1234',
      );
      await animals.addBatch([
        cow,
        AnimalDraft(
          tag: '0412/1',
          tagTemp: true,
          species: Species.cattle,
          sex: Sex.male,
          birthDate: day('2026-12-20'),
          motherTag: '0412',
          sireTag: 'Батыр',
        ),
        const AnimalDraft(tag: 'A-7', species: Species.sheep, sex: Sex.male),
        const AnimalDraft(tag: '7', species: Species.sheep, sex: Sex.female),
      ]);
      await animals.leave(
        (await herd())['7']!.id,
        date: day('2026-12-01'),
        reason: LeftReason.sold,
      );
      final table = herdTable(
        l10n,
        herd: await animals.watchHerd().first,
        left: await animals.watchLeft().first,
        today: today,
        settings: settings,
      );

      final farm = animals;
      for (final file in [xlsxFile(table, sheet: 'Стадо'), csvFile(table)]) {
        final sheet = (await readHerdList(file)).single;
        animals = farm;
        expect(counts(await plan(sheet)), (0, 0, 3, 1, 0));

        // On an empty phone.
        animals = await empty();
        final found = await plan(sheet);
        expect(counts(found), (3, 0, 0, 1, 0));
        await loadHerdList(animals, found);
        final cards = await herd();
        expect(cards.keys, unorderedEquals(['0412', '0412/1', 'A-7']));
        final loaded = cards['0412']!;
        expect(
          (loaded.birthDate, loaded.birthApprox, loaded.inzh),
          (cow.birthDate, true, cow.inzh),
        );
        expect((loaded.motherTag, loaded.sex), (cow.motherTag, Sex.female));
        final calf = cards['0412/1']!;
        expect(
          (calf.motherTag, calf.sireTag, calf.tagTemp, calf.birthApprox),
          ('0412', 'Батыр', true, false),
        );
        expect(cards['A-7']!.species, Species.sheep);
      }
    });
  }
});

/// A phone that is switched off after some [calls].
class _BreaksAfter implements AnimalRepository {
  _BreaksAfter(this._animals, {required this.calls});

  final AnimalRepository _animals;
  int calls;

  @override
  Future<BatchResult> addBatch(List<AnimalDraft> drafts) =>
      calls-- > 0 ? _animals.addBatch(drafts) : throw StateError('off');

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
