import 'dart:math';

import '../repositories/animal_repository.dart';
import 'herd_list_plan.dart';

/// Writes the [plan] to the herd in parts, so the phone goes on answering.
///
/// Every part is saved whole. When something stops it, a new plan from the same
/// file has only the rest. Calls [onProgress] with how many animals are done.
Future<({int added, int updated})> loadHerdList(
  AnimalRepository animals,
  HerdListPlan plan, {
  void Function(int done)? onProgress,
}) async {
  for (final id in plan.examples) {
    await animals.delete(id);
  }
  final completed = plan.completed.entries.toList();
  var done = 0;
  var updated = 0;
  for (final part in _parts(completed)) {
    updated += await animals.completeBatch(Map.fromEntries(part));
    onProgress?.call(done += part.length);
  }
  var added = 0;
  for (final part in _parts(plan.added)) {
    added += (await animals.addBatch(part)).added;
    onProgress?.call(done += part.length);
  }
  return (added: added, updated: updated);
}

Iterable<List<T>> _parts<T>(List<T> all) sync* {
  const size = AnimalRepository.maxBatch;
  for (var start = 0; start < all.length; start += size) {
    yield all.sublist(start, min(start + size, all.length));
  }
}
