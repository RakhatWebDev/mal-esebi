import 'dart:async';

import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';

/// What the phone tells the app about its network.
class FakeConnectivity extends ConnectivityPlatform {
  final changes = StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => changes.stream;
}
