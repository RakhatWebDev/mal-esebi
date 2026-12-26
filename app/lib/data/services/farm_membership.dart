import '../../domain/models/models.dart';

/// To open another farm, the phone has to forget [count] changes that the server
/// did not take.
class RefusedChangesException implements Exception {
  const RefusedChangesException(this.count);

  final int count;
}

/// Moves the farm of this phone to the server and decides who works on it.
///
/// Everything here needs a network. Every method that asks the server throws
/// `AuthFailure` when it cannot do its job. The records on the phone are safe
/// then, and it can be called again.
abstract interface class FarmMembership {
  /// The account of this phone on the server. Null while the farm is only on
  /// this phone.
  Stream<String?> watchUserId();

  /// Registers the farm of this phone. The answer has the code for workers.
  /// Safe to repeat after a failure.
  ///
  /// Null when the server has this farm under another account, as after a
  /// backup was opened on a new phone. Only [restore] returns the owner there.
  Future<Farm?> create({required String name, String? displayName});

  /// Joins the farm of the owner as a worker. Null when there is no farm with
  /// this code.
  ///
  /// Animals of a farm that is only on this phone move there too. If the phone
  /// was in another farm of the server, their animals leave the phone. Changes
  /// that the server refused are nowhere else and would be lost, so without
  /// [forgetRefused] the phone stays in the previous farm then, and
  /// [RefusedChangesException] is thrown.
  Future<Farm?> join(
    String code, {
    String? displayName,
    bool forgetRefused = false,
  });

  /// Opens the farm of a lost phone. Null when the key is wrong. Never loses
  /// refused changes: throws [RefusedChangesException], see [join].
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
