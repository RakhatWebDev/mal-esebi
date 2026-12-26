import 'dart:convert';
import 'dart:io';

import 'package:app/data/services/lidar_weigh_service.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, String> _messages(String language) {
  final file = File('lib/l10n/app_$language.arb').readAsStringSync();
  final arb = jsonDecode(file) as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value) in arb.entries)
      if (!key.startsWith('@')) key: value as String,
  };
}

/// Keys from the first column of the tables in `contracts/l10n-keys.md`.
Set<String> _contractKeys() {
  final code = RegExp(r'`(\w+)`');
  return {
    for (final line in File('../contracts/l10n-keys.md').readAsLinesSync())
      if (line.startsWith('| `'))
        for (final match in code.allMatches(line.split('|')[1])) match[1]!,
  };
}

/// Names in `{name}` and in `{name, plural, ...}`.
Set<String> _placeholders(String message) => {
  for (final match in RegExp(r'\{(\w+)(\}|, )').allMatches(message)) match[1]!,
};

void main() {
  final ru = _messages('ru');
  final kk = _messages('kk');

  test('every key has a text in both languages', () {
    expect(kk.keys.toSet(), ru.keys.toSet());
    for (final texts in [ru, kk]) {
      expect(texts.entries.where((e) => e.value.trim().isEmpty), isEmpty);
    }
  });

  test('the keys are the ones in the contract', () {
    expect(ru.keys.toSet(), _contractKeys());
  });

  test('both languages use the same placeholders', () {
    for (final key in ru.keys) {
      expect(_placeholders(kk[key]!), _placeholders(ru[key]!), reason: key);
    }
  });

  for (final language in ['ru', 'kk']) {
    final l10n = lookupAppLocalizations(Locale(language));

    test(
      '$language: a value is not torn from its unit at the end of a line',
      () {
        for (final value in [
          l10n.valueKg('5'),
          l10n.valueTonnes('5'),
          l10n.valueDays('5'),
          l10n.valuePercent('5'),
          l10n.weightRange('5', '6'),
        ]) {
          expect(value, isNot(contains(' ')));
        }
        expect(l10n.animalSalePrice('5'), endsWith('5\u00a0₸'));
      },
    );

    test('$language: every code has its own text', () {
      void check(String Function(String) text, Iterable<String> codes) {
        final fallback = text('no such code');
        for (final code in codes) {
          expect(text(code), isNot(fallback), reason: code);
        }
      }

      final groups = AnimalGroup.values.map((v) => v.code);
      check(l10n.groupPlural, groups);
      check(l10n.groupSingle, groups);
      check(l10n.species, Species.values.map((v) => v.code));
      check(l10n.sex, Sex.values.map((v) => v.code));
      check(l10n.weightSource, WeighingSource.values.map((v) => v.code));
      check(l10n.memberRole, MemberRole.values.map((v) => v.code));
      check(l10n.failedReason, OpErrorCode.values.map((v) => v.code));
      final species = Species.values.map((v) => v.code);
      check(l10n.fieldSire, species);
      check(l10n.dueLabel, species);
      final left = LeftReason.values.map((v) => v.code);
      check(l10n.leftReason, left);
      check((code) => l10n.leftOn(code, '5'), left);
      check(l10n.movementRow, ['start', 'born', 'bought', ...left, 'end']);
      final reasons = RefusalReason.values.map((v) => v.name);
      check(l10n.cameraHint, reasons);
      check(l10n.cameraRefused, reasons);
    });

    test('$language: thousands are separated by a space', () {
      expect(l10n.todayWeigh(1000), endsWith(': 1\u00a0000'));
    });
  }

  test('Russian endings follow the number', () {
    final l10n = lookupAppLocalizations(const Locale('ru'));
    expect([1, 2, 5, 11, 12, 21, 22, 25].map(l10n.ageYears), [
      '1 год',
      '2 года',
      '5 лет',
      '11 лет',
      '12 лет',
      '21 год',
      '22 года',
      '25 лет',
    ]);
    expect([1, 2, 5, 11, 21, 1000].map(l10n.valueHeads), [
      '1 голова',
      '2 головы',
      '5 голов',
      '11 голов',
      '21 голова',
      '1\u00a0000 голов',
    ]);
    expect(l10n.hayLeftBales('310', 1), 'Осталось 310\u00a0т, это 1 рулон');
    expect(l10n.hayLeftBales('310', 2), 'Осталось 310\u00a0т, это 2 рулона');
    expect(
      l10n.hayLeftBales('310', 775),
      'Осталось 310\u00a0т, это 775 рулонов',
    );
    expect(l10n.syncOffline(1), 'Нет сети · 1 ждёт');
    expect(l10n.syncOffline(12), 'Нет сети · 12 ждут');
  });

  test('Kazakh nouns do not change after a number', () {
    final l10n = lookupAppLocalizations(const Locale('kk'));
    expect([1, 2, 5].map(l10n.ageYears), ['1 жас', '2 жас', '5 жас']);
    expect([1, 2, 5].map(l10n.valueHeads), ['1 бас', '2 бас', '5 бас']);
  });

  test('a zero is left out', () {
    final l10n = lookupAppLocalizations(const Locale('ru'));
    expect(l10n.syncOffline(0), 'Нет сети');
    expect(l10n.syncSending(0), 'Подключение…');
    expect(l10n.doneAddedMany(120, 0), 'Добавлено: 120');
    expect(l10n.doneAddedMany(118, 2), 'Добавлено: 118, пропущено: 2');
  });

  // The button is quoted in the hint: they must stay the same.
  test('a hint names the button as it is written', () {
    for (final language in ['ru', 'kk']) {
      final l10n = lookupAppLocalizations(Locale(language));
      expect(l10n.fieldTagTempHint, contains('«${l10n.tagPlaced}»'));
    }
  });
}
