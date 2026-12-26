import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'photos_mobile';

/// Whether photos may be sent over the mobile network. Off means Wi-Fi only.
Future<bool> readPhotosMobile() async =>
    await SharedPreferencesAsync().getBool(_key) ?? false;

final photosMobileProvider = AsyncNotifierProvider<PhotosMobile, bool>(
  PhotosMobile.new,
);

class PhotosMobile extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => readPhotosMobile();

  Future<void> choose(bool allowed) async {
    state = AsyncData(allowed);
    await SharedPreferencesAsync().setBool(_key, allowed);
  }
}
