import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'start_postponed';

/// Whether «Позже» was pressed on this phone.
Future<bool> wasStartPostponed() async =>
    await SharedPreferencesAsync().getBool(_key) ?? false;

/// Set where the app starts: true when the farm is only on this phone, there is
/// a server to put it on, and nobody has pressed «Позже».
final firstStartProvider = Provider<bool>((ref) => false);

/// Whether the first screen still stands before the app.
final firstStartOpenProvider = NotifierProvider<FirstStartOpen, bool>(
  FirstStartOpen.new,
);

class FirstStartOpen extends Notifier<bool> {
  @override
  bool build() => ref.watch(firstStartProvider);

  /// The farm is on the server.
  void done() => state = false;

  Future<void> postpone() async {
    done();
    await SharedPreferencesAsync().setBool(_key, true);
  }
}
