import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';

const _key = 'language';

/// The language chosen on this phone earlier, null when there was no choice.
Future<String?> readSavedLanguage() async {
  final String? code;
  try {
    code = await SharedPreferencesAsync().getString(_key);
  } on Object {
    // A browser that blocks storage throws here.
    return null;
  }
  final known = AppLocalizations.supportedLocales.any(
    (locale) => locale.languageCode == code,
  );
  return known ? code : null;
}

/// The language of the app until one is chosen: that of the phone, or Russian
/// when the app does not have it.
Locale phoneLanguage(Locale? phone) =>
    AppLocalizations.supportedLocales.firstWhere(
      (locale) => locale.languageCode == phone?.languageCode,
      orElse: () => const Locale('ru'),
    );

/// Set at the start from [readSavedLanguage], so that the first screen is
/// already in the right language.
final savedLanguageProvider = Provider<String?>((ref) => null);

/// The chosen language. Null follows the phone.
final languageProvider = NotifierProvider<LanguageChoice, Locale?>(
  LanguageChoice.new,
);

class LanguageChoice extends Notifier<Locale?> {
  @override
  Locale? build() {
    final code = ref.watch(savedLanguageProvider);
    return code == null ? null : Locale(code);
  }

  Future<void> choose(String code) async {
    state = Locale(code);
    await SharedPreferencesAsync().setString(_key, code);
  }
}
