import 'package:app/domain/models/models.dart';
import 'package:app/ui/common/animal_texts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  Weighing weighing(WeighingSource source, {double? low, double? high}) =>
      Weighing(
        id: 'w',
        farmId: 'f',
        animalId: 'a',
        date: day('2026-12-25'),
        kg: 1012.5,
        source: source,
        kgLow: low,
        kgHigh: high,
        createdAt: noon,
      );

  group('a weight', () {
    for (final (shown, value) in [
      ('1\u00a0012,5\u00a0кг', weighing(WeighingSource.scale)),
      (
        '1\u00a0012,5\u00a0кг (930–1\u00a0100\u00a0кг), по фото',
        weighing(WeighingSource.photo, low: 930, high: 1100),
      ),
      (
        '1\u00a0012,5\u00a0кг, на глаз',
        weighing(WeighingSource.manualEstimate),
      ),
    ]) {
      test(
        'is «$shown»',
        () => expect(animalWeight(texts('ru'), value), shown),
      );
    }
  });
}
