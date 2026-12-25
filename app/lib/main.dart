import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/fakes/fake_farm.dart';
import 'ui/shell/language.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ProviderScope(
      overrides: [
        // The herd lives in memory until the database (T03) is ready.
        ...FakeFarm().overrides,
        savedLanguageProvider.overrideWithValue(await readSavedLanguage()),
      ],
      child: const MalEsebiApp(),
    ),
  );
}
