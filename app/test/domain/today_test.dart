import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/hay.dart';
import 'package:app/domain/herd.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/domain/today.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  List<TodayTask> tasks(List<HerdEntry> herd, {int pending = 0}) => todayTasks(
    countHerd(herd, today: today, settings: settings),
    const HayConfig(farmId: 'farm', stockT: 1),
    pending: pending,
  );

  test('an empty herd has no tasks', () {
    expect(tasks([], pending: 3), isEmpty);
  });

  test('a herd in order has only the hay', () {
    final only = tasks([entry('1')]).single as HayTask;
    expect(only.plan.lastsDays, 100);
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

  test('the hay is the same as on its own screen when it is given', () {
    final config = HayConfig(
      farmId: 'farm',
      stockT: 1,
      stockDate: day('2026-12-15'),
      feedingFrom: day('2026-12-15'),
    );
    final herd = [entry('1')];
    final plan = hayPlan(
      config,
      herd: herd,
      left: const [],
      settings: settings,
      today: today,
    );
    final counts = countHerd(herd, today: today, settings: settings);
    final only = todayTasks(counts, config, hayPlan: plan).single as HayTask;
    expect(only.plan, plan);
    expect(only.plan.lastsDays, 90);
  });
}
