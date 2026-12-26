import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/models.dart';
import '../common/farm_data.dart';

/// Only the owner deletes animals. The server refuses the others too.
final canDeleteAnimalsProvider = Provider<bool>(
  (ref) => ref.watch(myRoleProvider) == MemberRole.owner,
);
