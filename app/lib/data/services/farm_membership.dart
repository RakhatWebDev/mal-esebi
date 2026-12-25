import '../../domain/models/models.dart';

/// Moves the farm of this phone to the server and decides who works on it.
///
/// Everything here needs a network. Every method that asks the server throws
/// `AuthFailure` when it cannot do its job, and then nothing on the phone has
/// changed.
abstract interface class FarmMembership {
  /// The account of this phone on the server. Null while the farm is only on
  /// this phone.
  Stream<String?> watchUserId();

  /// Registers the farm of this phone. The answer has the code for workers.
  /// Safe to repeat after a failure.
  Future<Farm> create({required String name, String? displayName});

  /// Joins the farm of the owner as a worker. The animals already on this phone
  /// move there too. Null when there is no farm with this code.
  Future<Farm?> join(String code, {String? displayName});

  /// Opens the farm of a lost phone. Null when the key is wrong.
  Future<Farm?> restore(String key);

  /// Replaces the code for workers. Owner only.
  Future<void> changeCode();

  /// Closes the farm to someone who has left and replaces the code, so that
  /// they cannot come back with it. Owner only.
  Future<void> removeMember(String userId);

  /// A key for [restore]. The previous one stops working, and this one cannot
  /// be shown again.
  Future<String> createRecoveryKey();
}
