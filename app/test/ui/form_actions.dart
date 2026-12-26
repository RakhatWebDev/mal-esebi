import 'dart:async';

import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/common/labeled_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The input under the name [label].
Finder field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(LabeledField)),
  matching: find.byType(TextField),
);

String fieldText(WidgetTester tester, String label) =>
    tester.widget<TextField>(field(label)).controller!.text;

/// Sets today as the date of birth, in Russian.
final bornToday = find.widgetWithText(OutlinedButton, 'Сегодня');

/// Scrolls to [target] and presses it.
Future<void> press(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> pressText(WidgetTester tester, String text) =>
    press(tester, find.text(text).last);

Future<void> type(WidgetTester tester, String label, String text) async {
  await tester.enterText(field(label), text);
  await tester.pumpAndSettle();
}

extension ReadFarm on FakeFarm {
  Future<List<HerdEntry>> get herd => _now(animals.watchHerd());

  Future<Animal> animal(String tag) async => (await animals.findByTag(tag))!;

  Future<List<Weighing>> history(String tag) async =>
      _now(weighings.watchHistory((await animal(tag)).id));
}

/// The first value of [stream]. `Stream.first` also waits for the end of the
/// subscription, which never comes in the fake time of a widget test.
Future<T> _now<T>(Stream<T> stream) {
  final value = Completer<T>();
  late final StreamSubscription<T> values;
  values = stream.listen((v) {
    value.complete(v);
    unawaited(values.cancel());
  });
  return value.future;
}
