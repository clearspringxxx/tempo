import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/widgets/celebration_overlay.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/day_timeline_page.dart';
import 'package:tempo/features/habits/pages/home_page.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/check_progress.dart';
import 'package:tempo/features/habits/widgets/day_timeline_parts.dart';
import 'package:tempo/features/habits/widgets/timeline_week_strip.dart';

import 'support/app_harness.dart';

Future<void> _waitFor(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 80; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    if (done()) return;
  }
}

HabitsController _controller(WidgetTester tester) =>
    Provider.of<HabitsController>(
      tester.element(find.byType(DayTimelinePage)),
      listen: false,
    );

void main() {
  useEmptyStore();

  testWidgets('with nothing planned it explains what to do', (tester) async {
    await pumpScreen(tester, const DayTimelinePage());

    expect(find.text('Nothing planned for this day'), findsOneWidget);
    expect(find.byType(TimelineBlock), findsNothing);
  });

  testWidgets('planned habits are drawn in order with the free time between',
      (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'b',
        name: 'Run',
        order: 1,
        startMinute: 13 * 60,
        durationMinutes: 30,
      ),
      testHabit(
        id: 'a',
        name: 'Read',
        order: 0,
        startMinute: 9 * 60,
        durationMinutes: 60,
      ),
      testHabit(id: 'c', name: 'Water', order: 2),
    ]);
    await pumpScreen(tester, const DayTimelinePage());

    expect(find.byType(TimelineBlock), findsNWidgets(2));
    expect(find.byType(TimelineGap), findsOneWidget);
    expect(find.text('3h free'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^9:00\sAM - 10:00\sAM  ·  1h$')), findsOneWidget);
    expect(find.textContaining(RegExp(r'^1:00\sPM - 1:30\sPM  ·  30m$')), findsOneWidget);

    final blocks = tester.widgetList<TimelineBlock>(find.byType(TimelineBlock));
    expect(blocks.map((b) => b.habit.name), ['Read', 'Run']);

    expect(find.text('ANYTIME'), findsOneWidget);
    expect(find.text('Water'), findsOneWidget);
  });

  testWidgets('the check marks the habit for that day', (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'a',
        name: 'Read',
        startMinute: 9 * 60,
        durationMinutes: 60,
      ),
    ]);
    await pumpScreen(tester, const DayTimelinePage());

    final controller = _controller(tester);
    expect(controller.byId('a')!.isCompletedOn(AppClock.now()), isFalse);

    await tester.runAsync(() => tester.tap(find.byType(TimelineCheck)));
    await _waitFor(
      tester,
      () => controller.byId('a')!.isCompletedOn(AppClock.now()),
    );

    expect(controller.byId('a')!.isCompletedOn(AppClock.now()), isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('a weekly habit shows the ring on its plan card',
      (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'w',
        name: 'Gym',
        interval: HabitInterval.weekly,
        targetFrequency: 3,
        done: [AppClock.today()],
        startMinute: 9 * 60,
        durationMinutes: 30,
      ),
    ]);
    await pumpScreen(tester, const DayTimelinePage());

    expect(find.byType(WeeklyProgressRing), findsOneWidget);
    expect(find.text('33%'), findsOneWidget);
  });

  testWidgets('a new day moves the plan to the new today', (tester) async {
    addTearDown(() => AppClock.cutoffHour = 0);
    await pumpScreen(tester, const DayTimelinePage());
    expect(find.byTooltip('Today'), findsNothing);

    AppClock.cutoffHour = 24;
    _controller(tester).notifyListeners();
    await tester.pumpAndSettle();

    expect(find.byTooltip('Today'), findsNothing);
  });

  testWidgets('Today hides the day button until planning is on',
      (tester) async {
    await seedHabits(tester, [testHabit(id: 'a', name: 'Read')]);
    await pumpScreen(tester, const HomePage());

    expect(find.byIcon(LucideIcons.calendarClock), findsNothing);
  });

  testWidgets('a habit measured in amounts adds one tap at a time',
      (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'a',
        name: 'Water',
        kind: HabitKind.quantitative,
        perDayTarget: 8,
        unitLabel: 'glasses',
        startMinute: 9 * 60,
        durationMinutes: 30,
      ),
    ]);
    await pumpScreen(tester, const DayTimelinePage());

    final controller = _controller(tester);
    expect(find.text('0/8 glasses'), findsOneWidget);

    await tester.runAsync(() => tester.tap(find.byType(TimelineCheck)));
    await _waitFor(
      tester,
      () =>
          (controller.byId('a')!.completions[AppClock.now().dayKey]?.count ??
              0) >
          0,
    );

    expect(controller.byId('a')!.isCompletedOn(AppClock.now()), isFalse);
    expect(find.text('1/8 glasses'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('a future day can be checked ahead of time', (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'a',
        name: 'Read',
        startMinute: 9 * 60,
        durationMinutes: 30,
      ),
    ]);
    await pumpScreen(tester, const DayTimelinePage());

    final tomorrow = AppClock.today().addDays(1);
    await tester.tap(
      find.descendant(
        of: find.byType(TimelineWeekStrip),
        matching: find.text('${tomorrow.day}'),
      ),
    );
    await tester.pumpAndSettle();

    final controller = _controller(tester);
    expect(controller.byId('a')!.isCompletedOn(tomorrow), isFalse);
    expect(
      tester
          .widget<CelebrationOverlay>(find.byType(CelebrationOverlay))
          .trigger,
      0,
    );

    await tester.runAsync(() => tester.tap(find.byType(TimelineCheck)));
    await _waitFor(
      tester,
      () => controller.byId('a')!.isCompletedOn(tomorrow),
    );
    await tester.pump();

    expect(
      controller.byId('a')!.completions.containsKey(tomorrow.dayKey),
      isTrue,
    );
    expect(
      tester.widget<TimelineBlock>(find.byType(TimelineBlock)).done,
      isTrue,
    );
    expect(
      tester
          .widget<CelebrationOverlay>(find.byType(CelebrationOverlay))
          .trigger,
      greaterThan(0),
    );
  });

  testWidgets('the week arrows move the day and nothing is done yet',
      (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'a',
        name: 'Read',
        startMinute: 9 * 60,
        durationMinutes: 30,
        daysOld: 400,
      ),
    ]);
    await pumpScreen(tester, const DayTimelinePage());

    expect(find.byType(TimelineBlock), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.chevronRight));
    await tester.pumpAndSettle();

    expect(find.byType(TimelineBlock), findsOneWidget);
    final block = tester.widget<TimelineBlock>(find.byType(TimelineBlock));
    expect(block.done, isFalse);
    expect(find.byIcon(LucideIcons.calendarCheck), findsOneWidget);
  });
}
