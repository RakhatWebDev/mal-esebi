import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';

import 'farm_sync.dart';

/// Tells [FarmSync] when a try is worth it. For one listener.
Stream<WakeUp> watchWakeUps() {
  late final StreamController<WakeUp> wakeUps;
  late final StreamSubscription<void> network;
  late final AppLifecycleListener app;
  Timer? minutes;

  void countMinutes() => minutes = Timer.periodic(
    const Duration(minutes: 1),
    (_) => wakeUps.add(WakeUp.minute),
  );

  wakeUps = StreamController(
    onListen: () {
      network = Connectivity().onConnectivityChanged.listen((connections) {
        if (connections.contains(ConnectivityResult.none)) return;
        wakeUps.add(WakeUp.newChance);
      });
      app = AppLifecycleListener(
        onResume: () => wakeUps.add(WakeUp.newChance),
        onShow: countMinutes,
        // Nobody looks, so the battery and the traffic are more important.
        onHide: () => minutes?.cancel(),
      );
      countMinutes();
    },
    onCancel: () {
      minutes?.cancel();
      app.dispose();
      return network.cancel();
    },
  );
  return wakeUps.stream;
}
