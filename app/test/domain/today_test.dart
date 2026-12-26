import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/hay.dart';
import 'package:app/domain/herd.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/domain/today.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  List<TodayTask> tasks(
    List<HerdEntry> herd, {
    List<HerdEntry> left = const [],
    int pending = 0,
  }) {
    final counts = countHerd(
      herd,
      left: left,
      today: today,
      settings: settings,
    );
    const config = HayConfig(farmId: 'farm', stockT: 1);
    return todayTasks(
      counts,
      hayPlan(
        config,
        herd: herd,
        left: const [],
        settings: settings,
        today: today,
      ),
      pending: pending,
    );
  }

  test('an empty herd has no tasks', () {
    expect(tasks([], pending: 3), isEmpty);
  });

  test('a herd in order has only the hay', () {
    final only = tasks([entry('1')]).single as HayTask;
    expect(only.plan.lastsDays, 100);
  });

  test('examples can be deleted also after they left', () {
    final left = [
      entry('2', left: '2026-12-20', example: true),
      entry('3', left: '2026-12-20'),
    ];
    int examples(List<HerdEntry> herd) =>
        tasks(herd, left: left).whereType<ExamplesTask>().single.count;
    expect(examples([entry('1')]), 1);
    expect(examples([entry('1', example: true)]), 2);
    // The screen invites to add the first animal.
    expect(tasks([], left: left), isEmpty);
  });

  test('all tasks in the order of the screen', () {
    final all = tasks([
      entry('1', weighed: null),
      entry('2', approx: true, weighed: null),
      entry('3', example: true),
      entry('4', conflict: true),
      entry('5', conflict: true),
      entry('6', due: '2026-12-01'),
      entry('7', due: '2027-01-01'),
      entry('6/1', noTag: true, born: '2026-12-15'),
      entry('7/1', noTag: true, born: '2026-11-01'),
      entry('7/2', noTag: true, born: '2026-12-24'),
    ], pending: 12);
    expect(
      all.map(
        (task) => switch (task) {
          ExamplesTask(:final count) => 'examples $count',
          TagConflictTask(:final tag) => 'conflict $tag',
          TagsTask(:final count, :final late, :final deadline) =>
            'tags $count, $late late, next $deadline',
          CalvingTask(:final count, :final expecting) =>
            'calving $count of $expecting',
          WeighTask(:final count) => 'weigh $count',
          HayTask(:final plan) => 'hay ${plan.lastsDays}',
          ApproxAgeTask(:final count) => 'approx $count',
          PendingTask(:final count) => 'pending $count',
        },
      ),
      [
        'examples 1',
        'conflict 4',
        'conflict 5',
        'tags 2, 1 late, next 2027-01-11',
        'calving 1 of 2',
        'weigh 2',
        'hay 12',
        'approx 1',
        'pending 12',
      ],
    );
  });
}
