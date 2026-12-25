import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/models/models.dart';

/// The account of this phone, `AuthClient.userId`. Null while the farm is only
/// on this phone. Must be overridden once the phone can sign in: without it
/// nobody on a shared farm can delete animals.
final currentUserIdProvider = Provider<String?>((ref) => null);

final _membersProvider = StreamProvider<List<FarmMember>>(
  (ref) => ref.watch(farmRepositoryProvider).watchMembers(),
);

/// Only the owner deletes animals. A farm that exists only on this phone has no
/// members and belongs to the person who holds the phone.
final canDeleteAnimalsProvider = Provider<bool>((ref) {
  final members = ref.watch(_membersProvider).value;
  if (members == null) return false;
  if (members.isEmpty) return true;
  final me = ref.watch(currentUserIdProvider);
  return members.any((m) => m.userId == me && m.role == MemberRole.owner);
});
