import 'dart:async';

import 'package:app/sync/farm_sync.dart';
import 'package:app/sync/wake_ups.dart';
import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _Network network;
  late List<WakeUp> events;
  late StreamSubscription<WakeUp> listening;

  Future<void> listen(WidgetTester tester) async {
    network = _Network();
    ConnectivityPlatform.instance = network;
    events = [];
    listening = watchWakeUps().listen(events.add);
    await tester.pump();
  }

  // The future of `cancel` never completes in the time of a widget test.
  Future<void> stop(WidgetTester tester) {
    unawaited(listening.cancel());
    return tester.pump();
  }

  void leaveApp(WidgetTester tester) => [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ].forEach(tester.binding.handleAppLifecycleStateChanged);
  void openApp(WidgetTester tester) => [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ].forEach(tester.binding.handleAppLifecycleStateChanged);

  testWidgets('the network is back', (tester) async {
    await listen(tester);
    network.changes.add([ConnectivityResult.none]);
    await tester.pump();
    expect(events, isEmpty);
    network.changes.add([ConnectivityResult.mobile]);
    await tester.pump();
    expect(events, [WakeUp.newChance]);
    await stop(tester);
  });

  testWidgets('every minute, but only on the screen', (tester) async {
    await listen(tester);
    await tester.pump(const Duration(minutes: 3));
    expect(events, List.filled(3, WakeUp.minute));

    events.clear();
    leaveApp(tester);
    await tester.pump(const Duration(hours: 1));
    expect(events, isEmpty);

    openApp(tester);
    await tester.pump();
    expect(events, [WakeUp.newChance]);
    await tester.pump(const Duration(minutes: 2));
    expect(events, [WakeUp.newChance, WakeUp.minute, WakeUp.minute]);
    await stop(tester);
  });

  testWidgets('nothing goes on after the last listener', (tester) async {
    await listen(tester);
    await stop(tester);
    expect(network.changes.hasListener, isFalse);
    leaveApp(tester);
    openApp(tester);
    await tester.pump(const Duration(minutes: 5));
    expect(events, isEmpty);
  });
}

class _Network extends ConnectivityPlatform {
  final changes = StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => changes.stream;
}
