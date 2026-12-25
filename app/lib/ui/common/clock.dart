import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/models.dart';

/// The current time. Tests set their own.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The day at the farm. Changes at midnight, also in an app that stays open.
final todayProvider = Provider<CalendarDate>((ref) {
  final now = ref.watch(clockProvider)().toUtc();
  final today = CalendarDate.onFarm(now);
  final tomorrow = today.addDays(1);
  final midnight = DateTime.utc(
    tomorrow.year,
    tomorrow.month,
    tomorrow.day,
  ).subtract(CalendarDate.farmUtcOffset);

  final timer = Timer(midnight.difference(now), ref.invalidateSelf);
  // The timer stands still while the phone sleeps.
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref
    ..onDispose(timer.cancel)
    ..onDispose(lifecycle.dispose);
  return today;
});
