import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/herd.dart';
import '../../domain/models/models.dart';
import 'clock.dart';

final herdProvider = StreamProvider<List<HerdEntry>>(
  (ref) => ref.watch(animalRepositoryProvider).watchHerd(),
);

/// Animals that left the herd, the last to leave first.
final leftHerdProvider = StreamProvider<List<HerdEntry>>(
  (ref) => ref.watch(animalRepositoryProvider).watchLeft(),
);

final farmProvider = StreamProvider<Farm>(
  (ref) => ref.watch(farmRepositoryProvider).watch(),
);

final hayConfigProvider = StreamProvider<HayConfig>(
  (ref) => ref.watch(hayRepositoryProvider).watch(),
);

/// The account of this phone on the server. Null while the farm is only here.
final accountProvider = StreamProvider<String?>(
  (ref) =>
      ref.watch(farmMembershipProvider)?.watchUserId() ?? Stream.value(null),
);

final membersProvider = StreamProvider<List<FarmMember>>(
  (ref) => ref.watch(farmRepositoryProvider).watchMembers(),
);

/// The role of the person with this phone. Everyone owns a farm that is only on
/// their phone. Null until the server has told.
final myRoleProvider = Provider<MemberRole?>((ref) {
  final account = ref.watch(accountProvider);
  if (!account.hasValue) return null;
  if (account.value == null) return MemberRole.owner;
  return ref
      .watch(membersProvider)
      .value
      ?.where((member) => member.userId == account.value)
      .firstOrNull
      ?.role;
});

/// Null until the herd is read. It does not wait for those that left it.
final herdCountsProvider = Provider<HerdCounts?>((ref) {
  final herd = ref.watch(herdProvider).value;
  final farm = ref.watch(farmProvider).value;
  if (herd == null || farm == null) return null;
  return countHerd(
    herd,
    left: ref.watch(leftHerdProvider).value ?? const [],
    today: ref.watch(todayProvider),
    settings: farm.settings,
  );
});
