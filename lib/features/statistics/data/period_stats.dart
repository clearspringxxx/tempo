import 'package:flutter/foundation.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/statistics/data/habit_stats.dart';

enum StatsPeriod { week, month, year }

@immutable
class PeriodStats {
  const PeriodStats({
    required this.start,
    required this.end,
    required this.dailyCounts,
    required this.perHabit,
    required this.total,
    required this.activeDays,
    required this.rate,
    required this.perfectDays,
  });

  static final empty = PeriodStats(
    start: AppClock.today(),
    end: AppClock.today(),
    dailyCounts: const {},
    perHabit: const {},
    total: 0,
    activeDays: 0,
    rate: null,
    perfectDays: 0,
  );

  /// Inclusive day range actually counted (clamped to today).
  final DateTime start;
  final DateTime end;
  final Map<String, int> dailyCounts;
  final Map<String, int> perHabit;
  final int total;
  final int activeDays;

  /// Weighted completion rate, or null when no habit was due.
  final int? rate;
  final int perfectDays;

  static PeriodStats compute(List<Habit> habits, DateTime start, DateTime end) {
    final from = start.atMidnight;
    final today = AppClock.today();
    final to = end.atMidnight.isAfter(today) ? today : end.atMidnight;

    final daily = <String, int>{};
    final perHabit = <String, int>{};
    var total = 0;
    var done = 0.0;
    var possible = 0;

    for (final habit in habits) {
      var count = 0;
      for (var day = from; !day.isAfter(to); day = day.addDays(1)) {
        if (habit.isCompletedOn(day)) {
          daily[day.dayKey] = (daily[day.dayKey] ?? 0) + 1;
          count++;
        }
      }
      perHabit[habit.id] = count;
      total += count;
      final tally = habit.tally(from, to);
      done += tally.done * habit.difficultyWeight;
      possible += tally.days * habit.difficultyWeight;
    }

    var perfectDays = 0;
    for (var day = from; !day.isAfter(to); day = day.addDays(1)) {
      final due = habits.where((h) => HabitStats.isDueOn(h, day));
      if (due.isNotEmpty && due.every((h) => h.isCompletedOn(day))) {
        perfectDays++;
      }
    }

    return PeriodStats(
      start: from,
      end: to,
      dailyCounts: daily,
      perHabit: perHabit,
      total: total,
      activeDays: daily.length,
      rate: possible == 0 ? null : (done / possible * 100).round(),
      perfectDays: perfectDays,
    );
  }
}
