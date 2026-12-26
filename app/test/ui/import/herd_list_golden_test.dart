@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:app/data/export/spreadsheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pump_app.dart';
import '../sample_farm.dart';
import 'choose_list.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);
    // The whole page without scrolling.
    const size = Size(393, 1150);

    testWidgets('a list in $language', (tester) async {
      final files = ListFiles();
      await tester.openImport(
        files,
        farm: await sampleFarm(),
        language: language,
        size: size,
      );
      await tester.chooseList(
        files,
        csvFile([
          [
            for (final field in ['tag', 'inzh', 'species', 'sex', 'birth_date'])
              l10n.importColumn(field),
          ],
          for (final (tag, inzh, sex, born) in [
            ('0412', 'KZL112345678', 'f', '20.10.2021'),
            ('0701', 'KZL112345679', 'f', '04.03.2022'),
            ('0702', 'KZL112345680', 'm', '11.03.2022'),
            ('0508', null, 'm', '15.03.2023'),
            ('0703', 'KZL11234', 'f', '01.04.2022'),
            ('0704', null, 'f', '2024'),
            ('0704', null, 'f', null),
          ])
            [tag, inzh, l10n.species('cattle'), l10n.sex(sex), born],
        ]),
      );
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/list_$language.png'),
      );
    });

    testWidgets('unknown columns in $language', (tester) async {
      final files = ListFiles();
      await tester.openImport(
        files,
        farm: await sampleFarm(),
        language: language,
        size: size,
      );
      await tester.chooseList(
        files,
        csvFile([
          ['№', 'A', l10n.importColumn('sex')],
          [1, 'x', l10n.sex('f')],
          [2, 'y', l10n.sex('m')],
        ]),
      );
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/columns_$language.png'),
      );
    });
  }
}
