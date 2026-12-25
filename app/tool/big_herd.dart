import 'package:app/app.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Starts the app with 1000 animals in memory, to see how the lists scroll:
///
/// ```sh
/// flutter run --profile -t tool/big_herd.dart
/// ```
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final farm = FakeFarm();
  final today = CalendarDate.onFarm(DateTime.now());
  for (var i = 0; i < 1000; i++) {
    await farm.animals.add(
      AnimalDraft(
        tag: '$i'.padLeft(4, '0'),
        species: i % 9 == 0 ? Species.sheep : Species.cattle,
        sex: i % 4 == 0 ? Sex.male : Sex.female,
        birthDate: today.addDays(-40 - i * 7 % 2600),
        birthApprox: i % 5 == 0,
      ),
      firstWeighing: i % 3 == 0
          ? null
          : WeighingDraft(date: today.addDays(-(i % 60)), kg: 90 + i / 2),
    );
  }
  runApp(ProviderScope(overrides: farm.overrides, child: const MalEsebiApp()));
}
