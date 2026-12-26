import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'last_backup';

/// When the newest copy was made that was shared or put in the downloads, null
/// when there is none.
final lastBackupProvider = AsyncNotifierProvider<LastBackup, DateTime?>(
  LastBackup.new,
);

class LastBackup extends AsyncNotifier<DateTime?> {
  @override
  Future<DateTime?> build() async =>
      DateTime.tryParse(await SharedPreferencesAsync().getString(_key) ?? '');

  Future<void> save(DateTime madeAt) async {
    state = AsyncData(madeAt);
    await SharedPreferencesAsync().setString(
      _key,
      madeAt.toUtc().toIso8601String(),
    );
  }
}
