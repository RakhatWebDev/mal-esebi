import 'dart:async';
import 'dart:convert';

import 'package:app/data/export/farm_backup.dart';
import 'package:app/data/export/phone_files.dart';
import 'package:app/data/export/spreadsheet.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/data/services/sync_service.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/settings/export_table.dart';
import 'package:archive/archive.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../data/export/full_farm.dart';
import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// The person and the other apps of the phone.
class _PhoneFiles implements PhoneFiles {
  final shared = <({String name, String mimeType, Uint8List bytes})>[];

  /// What happens to the next files, the last one again and again.
  List<ShareOutcome?> outcomes = [ShareOutcome.shared];
  Uint8List? chosen;
  bool canRead = true;

  @override
  Future<ShareOutcome> share({
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    shared.add((name: name, mimeType: mimeType, bytes: bytes));
    final outcome = outcomes.length > 1
        ? outcomes.removeAt(0)
        : outcomes.single;
    return outcome ?? (throw StateError('no space'));
  }

  @override
  Future<Uint8List?> choose() async =>
      canRead ? chosen : throw StateError('not downloaded yet');
}

/// A phone that takes its time.
class _SlowBackup extends FarmBackup {
  _SlowBackup(super.db);

  final waiting = Completer<void>();

  @override
  Future<Uint8List> make() => waiting.future.then((_) => super.make());

  @override
  Future<void> restore(BackupFile file) =>
      waiting.future.then((_) => super.restore(file));
}

void main() {
  final l10n = texts('ru');
  late AppDatabase db;
  late FakeFarm farm;
  late _PhoneFiles files;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    files = _PhoneFiles();
    farm = FakeFarm(now: () => noon);
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await fillFarm(db);
  });

  Future<void> open(
    WidgetTester tester, {
    MemberRole? role,
    String language = 'ru',
    Size size = iPhonePro,
    double textScale = 1,
    FarmBackup? backup,
  }) async {
    if (role != null) farm.membership.signIn(role);
    await pumpApp(
      tester,
      farm: farm,
      language: language,
      size: size,
      textScale: textScale,
      overrides: [
        farmBackupProvider.overrideWithValue(
          backup ?? FarmBackup(db, now: () => noon),
        ),
        phoneFilesProvider.overrideWithValue(files),
      ],
    );
    await press(tester, find.byTooltip(texts(language).settingsTitle));
  }

  final lastCopy = l10n.settingsBackupLast('25 декабря 2026');

  group('a copy', () {
    testWidgets('is shared, and its date stays', (tester) async {
      await open(tester);
      expect(find.text(l10n.settingsBackupHint), findsOneWidget);
      expect(find.text(l10n.settingsBackupNever), findsOneWidget);
      await pressText(tester, l10n.settingsBackup);
      final file = files.shared.single;
      expect(
        (file.name, file.mimeType),
        ('mal-esebi-2026-12-25.json', 'application/json'),
      );
      expect(FarmBackup(db).read(file.bytes).createdAt, noon);
      expect(find.text(l10n.doneBackup), findsOneWidget);
      expect(find.text(lastCopy), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await open(tester);
      expect(find.text(lastCopy), findsOneWidget);
      expect(find.text(l10n.settingsBackupNever), findsNothing);
    });

    testWidgets('in the downloads still has to be sent', (tester) async {
      files.outcomes = [ShareOutcome.downloaded];
      await open(tester);
      await pressText(tester, l10n.settingsBackup);
      expect(find.text(l10n.doneBackupDownloaded), findsOneWidget);
      expect(find.text(lastCopy), findsOneWidget);
    });

    testWidgets('that was not sent does not count', (tester) async {
      files.outcomes = [ShareOutcome.cancelled];
      await open(tester);
      await pressText(tester, l10n.settingsBackup);
      expect(files.shared, hasLength(1));
      expect(find.text(l10n.doneBackup), findsNothing);
      expect(find.text(l10n.settingsBackupNever), findsOneWidget);
    });

    testWidgets('of a big herd takes a while', (tester) async {
      final backup = _SlowBackup(db);
      await open(tester, backup: backup);
      await pressText(tester, l10n.settingsBackup);
      final button = find.widgetWithText(FilledButton, l10n.exportWait);
      expect(tester.widget<FilledButton>(button).enabled, isFalse);
      backup.waiting.complete();
      await tester.pumpAndSettle();
      expect(find.text(l10n.exportWait), findsNothing);
      expect(find.text(lastCopy), findsOneWidget);
    });

    testWidgets('opens alone, without another file over it', (tester) async {
      final backup = _SlowBackup(db);
      bool isOn(String label) => tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text(label),
              matching: find.bySubtype<ButtonStyleButton>(),
            ),
          )
          .enabled;
      await open(tester, backup: backup);
      expect(isOn(l10n.settingsExport), isTrue);
      await pressText(tester, l10n.settingsBackup);
      expect(isOn(l10n.settingsExport), isFalse);
      expect(isOn(l10n.settingsExportCsv), isFalse);

      // The person may leave without waiting for the file.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsExport), findsNothing);
      backup.waiting.complete();
      await tester.pumpAndSettle();
      expect(files.shared, isEmpty);
      await press(tester, find.byTooltip(l10n.settingsTitle));
      expect(isOn(l10n.settingsExport), isTrue);
    });

    testWidgets('waits for another tap when the browser asks for it', (
      tester,
    ) async {
      files.outcomes = [ShareOutcome.needsTap, ShareOutcome.shared];
      await open(tester);
      await pressText(tester, l10n.settingsBackup);
      expect(find.text(l10n.exportReady), findsOneWidget);
      expect(find.text(l10n.settingsBackupNever), findsOneWidget);
      await pressText(tester, l10n.exportSend);
      expect(files.shared, hasLength(2));
      expect(files.shared[1].bytes, same(files.shared[0].bytes));
      expect(find.text(lastCopy), findsOneWidget);
      expect(find.text(l10n.exportReady), findsNothing);
      expect(find.text(l10n.settingsBackup), findsOneWidget);
    });

    testWidgets('that waited for the tap too long is made again', (
      tester,
    ) async {
      files.outcomes = [
        ShareOutcome.needsTap,
        ShareOutcome.needsTap,
        ShareOutcome.shared,
      ];
      await open(tester);
      await pressText(tester, l10n.settingsBackup);
      await db.delete(db.animals).go();
      await tester.pump(const Duration(hours: 20));
      await pressText(tester, l10n.exportSend);
      expect(find.text(l10n.exportReady), findsOneWidget);
      await pressText(tester, l10n.exportSend);
      expect(
        files.shared.map((file) => FarmBackup(db).read(file.bytes).heads),
        [2, 0, 0],
      );
      expect(files.shared.last.name, 'mal-esebi-2026-12-26.json');
      expect(
        find.text(l10n.settingsBackupLast('26 декабря 2026')),
        findsOneWidget,
      );
    });

    testWidgets('has the date when it was made', (tester) async {
      final backup = _SlowBackup(db);
      await open(tester, backup: backup);
      // Two minutes before midnight at the farm.
      await tester.pump(const Duration(hours: 11, minutes: 58));
      await pressText(tester, l10n.settingsBackup);
      await tester.pump(const Duration(minutes: 5));
      backup.waiting.complete();
      await tester.pumpAndSettle();
      expect(find.text(lastCopy), findsOneWidget);
    });

    testWidgets('that failed is told about and can be made again', (
      tester,
    ) async {
      files.outcomes = [null, ShareOutcome.shared];
      await open(tester);
      await pressText(tester, l10n.settingsBackup);
      expect(tester.takeException(), isStateError);
      expect(find.text(l10n.errorUnknown), findsOneWidget);
      expect(find.text(l10n.settingsBackupNever), findsOneWidget);
      await pressText(tester, l10n.settingsBackup);
      expect(find.text(lastCopy), findsOneWidget);
    });
  });

  group('restoring', () {
    final copyTime = DateTime.utc(2026, 11, 30, 20);
    late Uint8List copy;

    setUp(() async {
      copy = await FarmBackup(db, now: () => copyTime).make();
      await db.delete(db.animals).go();
      await farm.addAnimal('1');
      await farm.addAnimal('2');
      await farm.addAnimal('3');
    });

    Future<int> animals() async => (await db.select(db.animals).get()).length;

    testWidgets('asks first and then replaces the records', (tester) async {
      files.chosen = copy;
      await open(tester);
      await pressText(tester, l10n.settingsRestore);
      // At 20:00 UTC it is already the next day at the farm.
      expect(find.text(l10n.settingsRestoreConfirm), findsOneWidget);
      expect(
        find.text(l10n.settingsRestoreDetails('1 декабря 2026', '2', '3')),
        findsOneWidget,
      );
      await pressText(tester, l10n.cancel);
      expect(await animals(), 0);

      await pressText(tester, l10n.settingsRestore);
      await pressText(tester, l10n.settingsRestoreAction);
      expect(await animals(), greaterThan(0));
      expect(find.text(l10n.doneRestored('2')), findsOneWidget);
      expect(
        find.text(l10n.settingsBackupLast('1 декабря 2026')),
        findsOneWidget,
      );
    });

    testWidgets('a big herd takes a while', (tester) async {
      files.chosen = copy;
      final backup = _SlowBackup(db);
      await open(tester, backup: backup);
      await pressText(tester, l10n.settingsRestore);
      await pressText(tester, l10n.settingsRestoreAction);
      final button = find.widgetWithText(OutlinedButton, l10n.exportWait);
      expect(tester.widget<OutlinedButton>(button).enabled, isFalse);
      backup.waiting.complete();
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsRestore), findsOneWidget);
      expect(find.text(l10n.doneRestored('2')), findsOneWidget);
    });

    testWidgets('does nothing when no file was chosen', (tester) async {
      await open(tester);
      await pressText(tester, l10n.settingsRestore);
      expect(find.text(l10n.settingsRestoreConfirm), findsNothing);
      expect(find.text(l10n.settingsRestore), findsOneWidget);
    });

    testWidgets('says why a file does not fit', (tester) async {
      await open(tester);
      files.chosen = Uint8List.sublistView(copy, 0, copy.length ~/ 2);
      await pressText(tester, l10n.settingsRestore);
      expect(find.text(l10n.errorBackupDamaged), findsOneWidget);

      files.chosen = utf8.encode(
        utf8.decode(copy).replaceFirst('"version":', '"version":9'),
      );
      await pressText(tester, l10n.settingsRestore);
      expect(find.text(l10n.errorBackupDamaged), findsNothing);
      expect(find.text(l10n.errorBackupNewer), findsOneWidget);
      expect(await animals(), 0);

      files.chosen = copy;
      await pressText(tester, l10n.settingsRestore);
      await pressText(tester, l10n.settingsRestoreAction);
      expect(find.text(l10n.errorBackupNewer), findsNothing);
      expect(await animals(), greaterThan(0));
    });

    testWidgets('says when the phone could not do it', (tester) async {
      files
        ..chosen = copy
        ..canRead = false;
      final backup = _SlowBackup(db);
      await open(tester, backup: backup);
      await pressText(tester, l10n.settingsRestore);
      expect(tester.takeException(), isStateError);
      expect(find.text(l10n.errorUnknown), findsOneWidget);

      files.canRead = true;
      await pressText(tester, l10n.settingsRestore);
      await pressText(tester, l10n.settingsRestoreAction);
      expect(find.text(l10n.errorUnknown), findsNothing);
      backup.waiting.completeError(StateError('no space'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isStateError);
      expect(find.text(l10n.errorUnknown), findsOneWidget);
      expect(find.text(l10n.settingsRestore), findsOneWidget);
    });

    testWidgets('is refused when the farm got to the server meanwhile', (
      tester,
    ) async {
      files.chosen = copy;
      await open(tester);
      await pressText(tester, l10n.settingsRestore);
      await db
          .update(db.syncStates)
          .write(const SyncStatesCompanion(userId: Value('me')));
      await pressText(tester, l10n.settingsRestoreAction);
      expect(find.text(l10n.settingsRestoreConnected), findsOneWidget);
      expect(await animals(), 0);
    });

    testWidgets('is offered only while the farm is on this phone alone', (
      tester,
    ) async {
      await open(tester);
      expect(find.text(l10n.settingsRestore), findsOneWidget);
      expect(find.text(l10n.settingsRestoreConnected), findsNothing);
      expect(find.text(l10n.settingsBackupKeyHint), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await open(tester, role: MemberRole.owner);
      expect(find.text(l10n.settingsRestore), findsNothing);
      expect(find.text(l10n.settingsRestoreConnected), findsOneWidget);
      expect(find.text(l10n.settingsBackupKeyHint), findsOneWidget);

      // Taken out of the farm: no key any more, but the copy is still possible.
      await tester.pumpWidget(const SizedBox());
      farm.sync.status = const SyncStatus(phase: SyncPhase.removed);
      await open(tester);
      expect(find.text(l10n.settingsBackup), findsOneWidget);
      expect(find.text(l10n.settingsRestore), findsNothing);
      expect(find.text(l10n.settingsRestoreConnected), findsNothing);
      expect(find.text(l10n.settingsBackupKeyHint), findsNothing);
    });
  });

  testWidgets('the herd is shared for Excel and as CSV', (tester) async {
    await farm.addAnimal('0412', weighed: scale('2026-12-01', 430.5));
    final sold = await farm.addAnimal('7');
    await farm.animals.leave(
      sold,
      date: day('2026-12-20'),
      reason: LeftReason.sold,
    );
    await open(tester);
    await pressText(tester, l10n.settingsExport);
    await pressText(tester, l10n.settingsExportCsv);
    final [excel, csv] = files.shared;
    expect(
      (excel.name, excel.mimeType),
      (
        'mal-esebi-2026-12-25.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ),
    );
    expect((csv.name, csv.mimeType), ('mal-esebi-2026-12-25.csv', 'text/csv'));
    final rows = herdTable(
      l10n,
      herd: await farm.herd,
      left: await now(farm.animals.watchLeft()),
      today: day('2026-12-25'),
      settings: const FarmSettings(),
    );
    expect(rows, hasLength(3));
    expect(csv.bytes, csvFile(rows));
    // The archive has the time in it, so only the sheets are the same.
    List<int> sheet(List<int> xlsx) => ZipDecoder()
        .decodeBytes(xlsx)
        .findFile('xl/worksheets/sheet1.xml')!
        .content;
    expect(
      sheet(excel.bytes),
      sheet(xlsxFile(rows, sheet: l10n.settingsExportTitle)),
    );
    expect(find.text(l10n.doneDownloaded), findsNothing);
    // A table does not replace a copy.
    expect(find.text(l10n.doneBackup), findsNothing);
    expect(find.text(l10n.settingsBackupNever), findsOneWidget);
  });

  testWidgets('says that the table is in the downloads', (tester) async {
    files.outcomes = [ShareOutcome.downloaded];
    await open(tester);
    expect(find.text(l10n.settingsExportCsvHint), findsOneWidget);
    await pressText(tester, l10n.settingsExport);
    expect(find.text(l10n.doneDownloaded), findsOneWidget);
    expect(find.text(l10n.settingsBackupNever), findsOneWidget);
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
        final l10n = texts(language);
        Future<void> check() async {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        files
          ..outcomes = [ShareOutcome.needsTap]
          ..chosen = utf8.encode('?');
        await open(tester, language: language, size: size, textScale: scale);
        await pressText(tester, l10n.settingsBackup);
        await check();
        await pressText(tester, l10n.settingsRestore);
        await check();
        await pressText(tester, l10n.settingsExport);
        await check();
        files.chosen = await FarmBackup(db).make();
        await pressText(tester, l10n.settingsRestore);
        await check();
        semantics.dispose();
      });
    }
  }
}
