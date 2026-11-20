import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/features/habits/data/completion.dart';
import 'package:tempo/features/habits/data/habit.dart';

void main() {
  final today = AppClock.now().atMidnight;
  final monday = today.startOfWeek(DateTime.monday);

  Habit habit({
    required int frequency,
    List<DateTime> done = const [],
    List<int> days = const [],
    List<int> restDays = const [],
  }) =>
      Habit(
        id: 'h',
        name: 'Gym',
        color: const Color(0xFF00FF00),
        order: 0,
        interval: HabitInterval.weekly,
        targetFrequency: frequency,
        weeklyDays: days,
        restDays: restDays,
        createdAt: monday.addDays(-30),
        completions: {
          for (final day in done)
            day.dayKey: Completion(date: day.dayKey, count: 1),
        },
      );

  group('weekly target met', () {
    test('reaching the target marks every day of that week', () {
      final last = monday.addDays(-7);
      final h = habit(frequency: 2, done: [last, last.addDays(1)]);
      expect(h.targetMetOn(last), isTrue);
      expect(h.targetMetOn(last.addDays(3)), isTrue);
      expect(h.targetMetOn(monday), isFalse, reason: 'next week starts over');
    });

    test('one short of the target marks nothing', () {
      final last = monday.addDays(-7);
      final h = habit(frequency: 2, done: [last]);
      for (var i = 0; i < 7; i++) {
        expect(h.targetMetOn(last.addDays(i)), isFalse, reason: 'day $i');
      }
    });

    test("today's own completion counts right away", () {
      final h = habit(frequency: 1, done: [today]);
      expect(h.targetMetOn(today), isTrue);
      expect(h.isCoveredOn(today), isFalse,
          reason: 'covered skips the day that was completed');
    });

    test('other intervals never report a period target', () {
      final daily = Habit(
        id: 'd',
        name: 'Daily',
        color: const Color(0xFF00FF00),
        order: 0,
        createdAt: monday.addDays(-30),
      );
      expect(daily.targetMetOn(today), isFalse);
    });
  });

  group('weekly days', () {
    test('a restriction only rings on the selected weekdays', () {
      final h = habit(frequency: 2, days: const [1, 5]);
      expect(h.ringsOnWeekday(DateTime.monday), isTrue);
      expect(h.ringsOnWeekday(DateTime.tuesday), isFalse);
      expect(h.ringsOnWeekday(DateTime.friday), isTrue);
      expect(h.ringsOnWeekday(DateTime.sunday), isFalse);
    });

    test('an empty list rings every day', () {
      final h = habit(frequency: 2);
      for (var day = 1; day <= 7; day++) {
        expect(h.ringsOnWeekday(day), isTrue, reason: 'day $day');
      }
    });

    test('rest days still silence a selected weekday', () {
      final h = habit(frequency: 2, days: const [1, 5], restDays: [5]);
      expect(h.ringsOnWeekday(DateTime.monday), isTrue);
      expect(h.ringsOnWeekday(DateTime.friday), isFalse);
    });
  });

  group('weeklyDays persistence', () {
    test('round-trips sorted', () {
      final h = habit(frequency: 2, days: const [5, 1, 3]);
      final back = Habit.fromMap(h.toMap());
      expect(back.weeklyDays, const [1, 3, 5]);
      expect(back.interval, HabitInterval.weekly);
      expect(back.targetFrequency, 2);
    });

    test('an unrestricted habit writes no key', () {
      final h = habit(frequency: 2);
      expect(h.toMap().containsKey('weeklyDays'), isFalse);
      expect(Habit.fromMap(h.toMap()).weeklyDays, isEmpty);
    });

    test('dirty values are cleaned on read', () {
      final map = habit(frequency: 2, days: const [1, 5]).toMap();
      map['weeklyDays'] = [5, 1, 5, 0, 8, 'x'];
      final back = Habit.fromMap(map);
      expect(back.weeklyDays, const [1, 5]);
    });
  });
}
