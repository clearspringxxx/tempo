import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tempo/core/database/local_store.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/features/habits/data/completion.dart';
import 'package:tempo/features/habits/data/day_plan.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/day_timeline_page.dart';
import 'package:tempo/features/habits/pages/home_page.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/features/statistics/data/habit_stats.dart';
import 'package:tempo/features/statistics/data/period_stats.dart';

import 'support/app_harness.dart';

final today = AppClock.today();
final floor = today.addDays(-5);

Completion done(DateTime day) =>
    Completion(date: day.dayKey, hour: 9, count: 1);

Habit habit({
  String id = 'h',
  HabitInterval interval = HabitInterval.daily,
  List<int> weekdays = const [],
  List<int> weeklyDays = const [],
  int every = 5,
  HabitKind kind = HabitKind.positive,
  double cost = 0,
  int startMinute = -1,
  int durationMinutes = 0,
  Map<String, Completion> completions = const {},
}) =>
    Habit(
      id: id,
      name: 'Habit',
      color: const Color(0xFF00FF00),
      order: 0,
      interval: interval,
      scheduleWeekdays: weekdays,
      weeklyDays: weeklyDays,
      scheduleEvery: every,
      kind: kind,
      dailyCost: cost,
      startMinute: startMinute,
      durationMinutes: durationMinutes,
      createdAt: today.addDays(-30),
      completions: completions,
    );

void main() {
  useEmptyStore();

  setUp(() => Habit.startFloor = null);
  tearDown(() => Habit.startFloor = null);

  group('the start floor gates every schedule', () {
    test('nothing is due before it, whatever the interval', () {
      Habit.startFloor = floor;
      final before = floor.addDays(-1);
      final schedules = [
        habit(),
        habit(interval: HabitInterval.weekdays, weekdays: [floor.weekday]),
        habit(interval: HabitInterval.weekly, weeklyDays: [floor.weekday]),
        habit(interval: HabitInterval.monthly),
        habit(interval: HabitInterval.everyXDays),
      ];
      for (final h in schedules) {
        expect(h.isScheduledOn(before), isFalse);
        expect(h.isScheduledOn(floor), isTrue);
      }
    });

    test('a day plan stays empty before the floor', () {
      Habit.startFloor = floor;
      final h = habit(startMinute: 9 * 60, durationMinutes: 30);
      expect(DayPlan.of([h], floor.addDays(-1)).isEmpty, isTrue);
      expect(DayPlan.of([h], floor).isEmpty, isFalse);
    });

    test('old check-ins stop counting without being deleted', () {
      final old = today.addDays(-10);
      final free = habit(completions: {old.dayKey: done(old)});
      expect(free.isCompletedOn(old), isTrue);

      Habit.startFloor = floor;
      final h = habit(completions: {old.dayKey: done(old)});
      expect(h.isCompletedOn(old), isFalse);
      expect(h.tally(today.addDays(-20), today).days, 6);
      expect(h.totalCompletions, 0);
    });
  });

  group('statistics follow the floor', () {
    test('period totals ignore what happened before it', () {
      final old = today.addDays(-10);
      Habit.startFloor = floor;
      final h = habit(completions: {old.dayKey: done(old)});

      final stats = PeriodStats.compute([h], today.addDays(-20), today);
      expect(stats.total, 0);
      expect(stats.perHabit['h'], 0);
      expect(stats.rate, 0);
    });

    test('a negative habit does not count clean days it never lived', () {
      Habit.startFloor = today.addDays(-9);
      final h = habit(kind: HabitKind.negative, cost: 2);
      expect(h.cleanDays, 10);
      expect(h.moneySaved, 20);
      expect(h.tally(today.addDays(-20), today).days, 10);
    });

    test('due days only start on the floor', () {
      Habit.startFloor = floor;
      final h = habit();
      expect(HabitStats.isDueOn(h, floor.addDays(-1)), isFalse);
      expect(HabitStats.isDueOn(h, floor.addDays(1)), isTrue);
    });
  });

  group('dropping old check-ins', () {
    test('dropBefore removes and reports what it deleted', () async {
      final days = [
        today.addDays(-10),
        today.addDays(-9),
        today.addDays(-8),
        today,
      ];
      await LocalStore.writeHabit(
        habit(completions: {for (final d in days) d.dayKey: done(d)}),
      );

      final removed = await LocalStore.dropBefore(
        LocalStore.readHabits().values,
        floor,
      );

      expect(removed, 3);
      expect(LocalStore.habit('h')!.completions.keys, [today.dayKey]);
    });

    test('a first run starts today', () async {
      final settings = SettingsController();
      expect(settings.startDate, AppClock.today());
      Habit.startFloor = null;
    });

    test('an upgrade keeps the oldest record instead of today', () async {
      await LocalStore.writeHabit(habit());
      final settings = SettingsController();
      expect(settings.startDate, today.addDays(-30));
      Habit.startFloor = null;
    });

    test('the floor survives a restart', () async {
      await SettingsController().setStartDate(floor);
      await coldStart();
      final settings = SettingsController();
      expect(settings.startDate, floor);
      Habit.startFloor = null;
    });
  });

  group('the pages wait for the start day', () {
    testWidgets('the plan shows only the start hint', (tester) async {
      await seedHabits(tester, [testHabit(id: 'a', name: 'Read', daysOld: 10)]);
      await tester.runAsync(
        () => LocalStore.writeSetting(
          'startDate',
          today.addDays(3).dayKey,
        ),
      );

      await pumpScreen(tester, const DayTimelinePage());

      expect(find.text('Read'), findsNothing);
      expect(find.text('Not started'), findsNothing);
      expect(find.textContaining('Plans begin on'), findsOneWidget);
      expect(find.text('Nothing planned for this day'), findsNothing);
    });

    testWidgets('today shows the same placeholders', (tester) async {
      await seedHabits(tester, [testHabit(id: 'a', name: 'Read', daysOld: 10)]);
      await tester.runAsync(
        () => LocalStore.writeSetting(
          'startDate',
          today.addDays(3).dayKey,
        ),
      );

      await pumpScreen(tester, const HomePage());

      expect(find.text('Read'), findsOneWidget);
      expect(find.text('Not started'), findsOneWidget);
    });
  });
}
