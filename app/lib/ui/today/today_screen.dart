import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/services/sync_service.dart';
import '../../domain/hay.dart';
import '../../domain/models/models.dart';
import '../../domain/today.dart';
import '../../l10n/app_localizations.dart';
import '../common/clock.dart';
import '../common/empty_herd.dart';
import '../common/farm_data.dart';
import '../common/theme.dart';
import '../shell/app_page.dart';
import '../shell/iphone_browser.dart';
import '../shell/router.dart';
import '../shell/sync_badge.dart';
import 'head_counts.dart';
import 'home_screen_hint.dart';
import 'task_view.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final counts = ref.watch(herdCountsProvider);
    final hay = ref.watch(hayConfigProvider).value;
    final today = ref.watch(todayProvider);
    final (onlyHere, pending) = switch (ref.watch(syncStatusProvider).value) {
      null => (false, 0),
      // Nothing is sent before the farm is on the server, so promise nothing.
      SyncStatus(phase: SyncPhase.localOnly || SyncPhase.removed) => (true, 0),
      SyncStatus(:final pending) => (false, pending),
    };
    return AppPage(
      title: l10n.tabToday,
      overline: _dateText(today, l10n.localeName),
      actions: [
        IconButton(
          onPressed: () => context.go(Routes.settings),
          tooltip: l10n.settingsTitle,
          color: AppColors.accent,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
      slivers: [
        if (counts != null && hay != null)
          CardList(
            children: [
              if (onlyHere && ref.watch(inIphoneBrowserProvider))
                HomeScreenHint(
                  hasRecords:
                      counts.total > counts.examples ||
                      counts.left > counts.leftExamples,
                ),
              if (counts.total == 0)
                const EmptyHerd()
              else ...[
                for (final task in todayTasks(
                  counts,
                  hayCalc(counts.byGroup, hay, today: today),
                  pending: pending,
                ))
                  TaskView(task, daysOnHay: hay.daysOnHay),
                HeadCounts(counts),
              ],
            ],
          ),
      ],
    );
  }
}

/// E.g. «Пятница, 25 декабря».
String _dateText(CalendarDate date, String language) {
  final text = DateFormat(
    'EEEE, d MMMM',
    language,
  ).format(DateTime(date.year, date.month, date.day));
  return text[0].toUpperCase() + text.substring(1);
}
