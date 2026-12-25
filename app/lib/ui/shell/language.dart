import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';

const _key = 'language';

/// The language chosen on this phone earlier, null when there was no choice.
Future<String?> readSavedLanguage() async {
  final code = await SharedPreferencesAsync().getString(_key);
  final known = AppLocalizations.supportedLocales.any(
    (locale) => locale.languageCode == code,
  );
  return known ? code : null;
}

/// Set in `main` from [readSavedLanguage], so that the first screen is already
/// in the right language.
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
