import 'package:app/app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (code, tagline) in [
    ('ru', 'Учёт скота'),
    ('kk', 'Мал есебін жүргізу'),
    ('en', 'Учёт скота'),
  ]) {
    testWidgets('phone language $code shows "$tagline"', (tester) async {
      tester.platformDispatcher.localesTestValue = [Locale(code)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await tester.pumpWidget(const MalEsebiApp());
      await tester.pumpAndSettle();
      expect(find.text('Мал есебі'), findsOneWidget);
      expect(find.text(tagline), findsOneWidget);
    });
  }
}
