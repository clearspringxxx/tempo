import 'package:flutter_test/flutter_test.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/statistics/data/period_stats.dart';

import 'support/app_harness.dart';

void main() {
  final end = AppClock.today().addDays(-7);
  final start = end.addDays(-6);

  test('counts completions, active days, rate and perfect days', () {
    final habit = testHabit(
      id: 'a',
      name: 'Read',
      done: [start, start.addDays(2)],
    );

    final stats = PeriodStats.compute([habit], start, end);

    expect(stats.total, 2);
    expect(stats.activeDays, 2);
    expect(stats.perHabit['a'], 2);
    expect(stats.dailyCounts[start.dayKey], 1);
    expect(stats.rate, (2 / 7 * 100).round());
    expect(stats.perfectDays, 2);
  });

  test('negative habits count clean days', () {
    final habit = testHabit(
      id: 'n',
      name: 'No sugar',
      kind: HabitKind.negative,
      done: [start.addDays(1)],
    );

    final stats = PeriodStats.compute([habit], start, end);

    expect(stats.total, 6);
    expect(stats.activeDays, 6);
    expect(stats.rate, (6 / 7 * 100).round());
    expect(stats.perfectDays, 6);
  });

  test('the range stops at today', () {
    final today = AppClock.today();
    final habit = testHabit(id: 'a', name: 'Read', done: [today]);

    final stats = PeriodStats.compute(
      [habit],
      today.subtract(const Duration(days: 3)),
      today.add(const Duration(days: 3)),
    );

    expect(stats.end, today);
    expect(stats.total, 1);
  });

  test('tracking habits are expected to be filtered out by the caller', () {
    final stats = PeriodStats.compute(const [], start, end);

    expect(stats.total, 0);
    expect(stats.activeDays, 0);
    expect(stats.rate, isNull);
    expect(stats.perfectDays, 0);
  });

  test('startOfWeek honors the configured first weekday', () {
    final now = AppClock.now();

    expect(now.startOfWeek(1).weekday, DateTime.monday);
    expect(now.startOfWeek(7).weekday, DateTime.sunday);
  });
}
