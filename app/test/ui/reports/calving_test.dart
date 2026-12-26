import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:app/data/export/phone_files.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/herd/herd_screen.dart';
import 'package:app/ui/reports/calving_plan.dart';
import 'package:app/ui/reports/calving_screen.dart';
import 'package:app/ui/reports/mark_due_screen.dart';
import 'package:app/ui/reports/share_report.dart';
import 'package:app/ui/settings/share_text.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// The other apps of the phone. The browser on it cannot share a table.
class _PhoneFiles implements PhoneFiles {
  final shared = <(String name, Uint8List bytes)>[];

  @override
  Future<ShareOutcome> share({
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    shared.add((name, bytes));
    return ShareOutcome.downloaded;
  }

  @override
  Future<Uint8List?> choose() => throw UnimplementedError();
}

/// «График отёла».
void main() {
  final l10n = texts('ru');
  late List<String> sentTexts;
  late Future<void> Function() onShare;
  late _PhoneFiles files;

  setUp(() {
    sentTexts = [];
    onShare = () async {};
    files = _PhoneFiles();
  });

  Future<FakeFarm> herd() async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('0410', due: '2026-11-01');
    await farm.addAnimal('0413', due: '2027-03-01', inzh: 'KZL112345673');
    await farm.addAnimal('0412', due: '2027-03-01');
    await farm.addAnimal('0120', species: Species.sheep, due: '2027-03-01');
    await farm.addAnimal('0500');
    final sold = await farm.addAnimal('0501', due: '2027-03-01');
    await farm.animals.leave(
      sold,
      date: day('2026-12-20'),
      reason: LeftReason.sold,
    );
    return farm;
  }

  Future<void> openPlan(
    WidgetTester tester, {
    FakeFarm? farm,
    String language = 'ru',
  }) async {
    final l10n = texts(language);
    await pumpApp(
      tester,
      farm: farm ?? await herd(),
      language: language,
      overrides: [
        shareTextProvider.overrideWithValue((text, {required origin}) {
          sentTexts.add(text);
          return onShare();
        }),
        phoneFilesProvider.overrideWithValue(files),
      ],
    );
    await openTab(tester, l10n.tabHerd);
    await press(tester, find.textContaining('${l10n.filterDue} '));
    await pressText(tester, l10n.duePlan);
    expect(find.byType(CalvingScreen), findsOneWidget);
  }

  for (final (language, months, text, table) in [
    (
      'ru',
      ['ноябрь 2026', 'март 2027'],
      '''
График отёла

КРС: 3 головы

ноябрь 2026: 1 голова
№ 0410

март 2027: 2 головы
№ 0412
№ 0413 · KZL112345673

Овцы: 1 голова

март 2027: 1 голова
№ 0120''',
      [
        ['Ожидаемые роды', 'Вид', 'Бирка', 'ИНЖ'],
        ['ноябрь 2026', 'КРС', '0410', null],
        ['март 2027', 'КРС', '0412', null],
        ['март 2027', 'КРС', '0413', 'KZL112345673'],
        ['март 2027', 'Овца', '0120', null],
      ],
    ),
    (
      'kk',
      ['қараша 2026', 'наурыз 2027'],
      '''
Төлдеу графигі

ІҚМ: 3 бас

қараша 2026: 1 бас
№ 0410

наурыз 2027: 2 бас
№ 0412
№ 0413 · KZL112345673

Қойлар: 1 бас

наурыз 2027: 1 бас
№ 0120''',
      [
        ['Төлдейтін айы', 'Түрі', 'Сырға', 'Жеке нөмірі'],
        ['қараша 2026', 'ІҚМ', '0410', null],
        ['наурыз 2027', 'ІҚМ', '0412', null],
        ['наурыз 2027', 'ІҚМ', '0413', 'KZL112345673'],
        ['наурыз 2027', 'Қой', '0120', null],
      ],
    ),
  ]) {
    final l10n = texts(language);

    group(language, () {
      testWidgets('heads by month, cattle and sheep apart', (tester) async {
        await openPlan(tester, language: language);
        for (final (name, count) in [
          (l10n.species('cattle'), 3),
          (l10n.groupPlural('sheep'), 1),
        ]) {
          final title = find.ancestor(
            of: find.text(name),
            matching: find.byType(Row),
          );
          expect(
            find.descendant(
              of: title,
              matching: find.text(l10n.valueHeads(count)),
            ),
            findsOneWidget,
            reason: name,
          );
        }
        expect(find.text(months.first), findsOneWidget);
        expect(find.text(months.last), findsNWidgets(2));
        expect(find.text(l10n.duePast), findsOneWidget);

        expect(find.text('№ 0412'), findsNothing);
        await press(tester, find.text(months.last).first);
        expect(find.text('№ 0412'), findsOneWidget);
        expect(find.text('№ 0413 · KZL112345673'), findsOneWidget);
        expect(find.text('№ 0120'), findsNothing);
      });

      testWidgets('is sent as a text and as a table', (tester) async {
        final farm = await herd();
        await openPlan(tester, farm: farm, language: language);
        await pressText(tester, l10n.shareText);
        expect(sentTexts, [text]);
        await pressText(tester, l10n.shareTable);
        final (name, bytes) = files.shared.single;
        expect(name, 'mal-esebi-calving-2026-12-25.xlsx');
        final book = ZipDecoder().decodeBytes(bytes);
        final cells = utf8.decode(
          book.findFile('xl/sharedStrings.xml')!.readBytes()!,
        );
        expect(find.text(l10n.doneDownloaded), findsOneWidget);
        // The zero of the tag is kept.
        expect(cells, contains('>0412<'));
        expect(calvingTable(l10n, calvingPlans(await farm.herd)), table);
      });

      testWidgets('nobody is marked yet', (tester) async {
        final farm = FakeFarm(now: () => noon);
        await farm.addAnimal('0412');
        await pumpApp(tester, farm: farm, language: language);
        await openTab(tester, l10n.tabHerd);
        await press(tester, find.text('${l10n.filterDue} 0'));
        expect(find.text(l10n.duePlanEmpty), findsOneWidget);
        await pressText(tester, l10n.duePlan);
        expect(find.byType(CalvingScreen), findsOneWidget);
        expect(find.text(l10n.duePlanEmpty), findsOneWidget);
        expect(find.byType(ShareReport), findsNothing);
        await pressText(tester, l10n.markMany);
        expect(find.byType(MarkDueScreen), findsOneWidget);
      });
    });
  }

  testWidgets('pressing «Отправить» twice sends once', (tester) async {
    await openPlan(tester);
    final closed = Completer<void>();
    onShare = () => closed.future;
    await pressText(tester, l10n.shareText);
    await pressText(tester, l10n.shareText);
    expect(sentTexts, hasLength(1));
    closed.complete();
    await tester.pumpAndSettle();
    await pressText(tester, l10n.shareText);
    expect(sentTexts, hasLength(2));
  });

  testWidgets('a plan that cannot be sent is not silent', (tester) async {
    await openPlan(tester);
    onShare = () async => throw StateError('Disk full');
    await pressText(tester, l10n.shareText);
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.errorUnknown), findsOneWidget);
  });

  testWidgets('the plan has all who are marked, in every filter and count', (
    tester,
  ) async {
    final farm = await herd();
    await openPlan(tester, farm: farm);
    final plans = calvingPlans(await farm.herd);
    final marked = {
      for (final animal in await farm.herd)
        if (animal.dueDate != null) animal.tag,
    };
    expect(plans.fold(0, (sum, plan) => sum + headsIn(plan)), marked.length);
    expect({
      for (final plan in plans)
        for (final animals in plan.months.values)
          for (final animal in animals) animal.tag,
    }, marked);
    await openTab(tester, l10n.tabHerd);
    expect(find.text('${l10n.filterDue} ${marked.length}'), findsOneWidget);
  });

  testWidgets('a change is shown at once', (tester) async {
    final farm = await herd();
    await openPlan(tester, farm: farm);
    await farm.animals.setDueDate('0410-f', null);
    await tester.pumpAndSettle();
    expect(find.text('ноябрь 2026'), findsNothing);
    expect(find.text(l10n.valueHeads(2)), findsNWidgets(2));
  });

  testWidgets('Back goes up step by step, and «Стадо» closes everything', (
    tester,
  ) async {
    await openPlan(tester);
    await pressText(tester, l10n.markMany);
    expect(find.byType(MarkDueScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MarkDueScreen), findsNothing);
    expect(find.byType(CalvingScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CalvingScreen), findsNothing);
    expect(find.byType(HerdScreen), findsOneWidget);
    // The list is still of those who are expected to calve.
    expect(find.text(l10n.duePlan), findsOneWidget);

    await pressText(tester, l10n.markMany);
    await tester.tap(find.text(l10n.duePlan));
    await tester.pumpAndSettle();
    expect(find.byType(CalvingScreen), findsOneWidget);
    await pressText(tester, l10n.markMany);
    await openTab(tester, l10n.tabHerd);
    expect(find.byType(MarkDueScreen), findsNothing);
    expect(find.byType(CalvingScreen), findsNothing);
    expect(find.byType(HerdScreen), findsOneWidget);
  });
}
