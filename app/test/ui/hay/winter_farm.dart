import 'package:app/data/fakes/fake_farm.dart';

import '../sample_farm.dart';

/// 100 cows eat a tonne a day. The [stock] was entered on [stockOn], and since
/// [from] they are on hay for 180 days.
Future<FakeFarm> winterFarm({
  double? stock = 100,
  String stockOn = '2026-12-01',
  String? from = '2026-11-01',
  int? baleKg,
}) async {
  var now = DateTime.parse('${stockOn}T07:00:00Z');
  final farm = FakeFarm(now: () => now);
  await farm.animals.addBatch([
    for (var i = 0; i < 100; i++) sampleDraft('$i'),
  ]);
  if (from != null) await farm.hay.setFeedingFrom(day(from));
  if (baleKg != null) await farm.hay.setBaleKg(baleKg);
  if (stock != null) await farm.hay.setStock(stock);
  now = noon;
  return farm;
}
