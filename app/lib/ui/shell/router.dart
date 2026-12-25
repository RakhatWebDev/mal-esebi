import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../add/add_screen.dart';
import '../animal/animal_screen.dart';
import '../hay/hay_screen.dart';
import '../herd/herd_screen.dart';
import '../today/today_screen.dart';
import '../weigh/weigh_screen.dart';
import 'app_shell.dart';

/// Addresses of the screens.
abstract final class Routes {
  static const today = '/today';
  static const herd = '/herd';
  static const weigh = '/weigh';
  static const add = '/add';
  static const addMany = '$add?mode=many';
  static const hay = '/hay';

  static String animal(String id) => '$herd/${Uri.encodeComponent(id)}';
}

final routerProvider = Provider<GoRouter>((ref) {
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
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, sections) => AppShell(sections: sections),
        // In the order of the bottom bar.
        branches: [
          section(Routes.today, (_) => const TodayScreen()),
          section(Routes.herd, (_) => const HerdScreen(), [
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
