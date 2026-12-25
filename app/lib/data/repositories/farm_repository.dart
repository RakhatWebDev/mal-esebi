import '../../domain/models/models.dart';

/// The farm on this phone. It exists from the first start, before anyone signs
/// in: until then it is known only to this phone.
abstract interface class FarmRepository {
  Stream<Farm> watch();

  /// Empty until the farm is registered on the server.
  Stream<List<FarmMember>> watchMembers();

  Future<void> rename(String name);

  Future<void> saveSettings(FarmSettings settings);
}
