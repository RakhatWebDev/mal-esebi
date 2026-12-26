import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../domain/models/models.dart';
import '../add/add_screen.dart';
import '../animal/animal_screen.dart';
import '../common/farm_data.dart';
import '../hay/hay_screen.dart';
import '../herd/herd_screen.dart';
import '../onboarding/create_farm_screen.dart';
import '../onboarding/first_start.dart';
import '../onboarding/join_farm_screen.dart';
import '../onboarding/restore_farm_screen.dart';
import '../onboarding/start_screen.dart';
import '../reports/calving_screen.dart';
import '../reports/mark_due_screen.dart';
import '../reports/mark_left_screen.dart';
import '../reports/movement_screen.dart';
import '../settings/settings_screen.dart';
import '../today/today_screen.dart';
import '../weigh/weigh_screen.dart';
import 'app_shell.dart';

/// Addresses of the screens.
abstract final class Routes {
  static const today = '/today';
  static const settings = '$today/settings';
  static const herd = '/herd';

  /// The plan of calving, and marking its month for one animal after another.
  static const calving = '$herd/calving';
  static const markDue = '$calving/mark';

  /// How the herd changed in a month, and marking one animal after another that
  /// left it.
  static const movement = '$herd/movement';
  static const markLeft = '$herd/leave';
  static const weigh = '/weigh';
  static const add = '/add';
  static const addMany = '$add?mode=many';
  static const hay = '/hay';

  /// The first screen: create a farm, join one, or later.
  static const start = '/start';
  static const createFarm = '$start/create';
  static const joinFarm = '$start/join';
  static const restoreFarm = '$start/restore';

  static String animal(String id) => '$herd/${Uri.encodeComponent(id)}';
}

final routerProvider = Provider<GoRouter>((ref) {
  ref.listen(myRoleProvider, (_, _) {}); // Keeps it ready for `redirect`.
  StatefulShellBranch section(
    String path,
    Widget Function(GoRouterState state) screen, [
    List<RouteBase> routes = const [],
  ]) => StatefulShellBranch(
    routes: [
      GoRoute(path: path, builder: (_, state) => screen(state), routes: routes),
    ],
  );

  final router = GoRouter(
    initialLocation: Routes.today,
    onException: (_, _, router) => router.go(Routes.today),
    redirect: (_, state) {
      final inStart = state.matchedLocation.startsWith(Routes.start);
      if (ref.read(firstStartOpenProvider)) {
        return inStart ? null : Routes.start;
      }
      if (!inStart || ref.read(farmMembershipProvider) == null) {
        return inStart ? Routes.today : null;
      }
      // The farm is on the server, so there is nothing to choose any more. But
      // a worker who was removed by mistake can enter the new code.
      final settled = ref.read(accountProvider).value != null;
      final canJoin =
          state.matchedLocation == Routes.joinFarm &&
          ref.read(myRoleProvider) != MemberRole.owner;
      return settled && !canJoin ? Routes.today : null;
    },
    routes: [
      GoRoute(
        path: Routes.start,
        builder: (_, _) => const StartScreen(),
        routes: [
          GoRoute(path: 'create', builder: (_, _) => const CreateFarmScreen()),
          GoRoute(path: 'join', builder: (_, _) => const JoinFarmScreen()),
          GoRoute(
            path: 'restore',
            builder: (_, _) => const RestoreFarmScreen(),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, sections) => AppShell(sections: sections),
        // In the order of the bottom bar.
        branches: [
          section(Routes.today, (_) => const TodayScreen(), [
            GoRoute(
              path: 'settings',
              builder: (_, _) => const SettingsScreen(),
            ),
          ]),
          section(Routes.herd, (_) => const HerdScreen(), [
            GoRoute(
              path: 'calving',
              builder: (_, _) => const CalvingScreen(),
              routes: [
                GoRoute(path: 'mark', builder: (_, _) => const MarkDueScreen()),
              ],
            ),
            GoRoute(
              path: 'movement',
              builder: (_, _) => const MovementScreen(),
            ),
            GoRoute(path: 'leave', builder: (_, _) => const MarkLeftScreen()),
            GoRoute(
              path: ':id',
              builder: (_, state) =>
                  AnimalScreen(id: state.pathParameters['id']!),
            ),
          ]),
          section(Routes.weigh, (_) => const WeighScreen()),
          section(
            Routes.add,
            (state) =>
                AddScreen(many: state.uri.queryParameters['mode'] == 'many'),
          ),
          section(Routes.hay, (_) => const HayScreen()),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
