@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pump_app.dart';

// Update with `flutter test --update-goldens --tags golden` on Linux: other
// systems draw letters a little differently.
void main() {
  for (final language in ['ru', 'kk']) {
    testWidgets('shell in $language', (tester) async {
      await pumpApp(tester, language: language);
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/shell_$language.png'),
      );
    });
  }
}
