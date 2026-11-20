import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:provider/provider.dart';
import 'package:tempo/features/habits/pages/home_page.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/check_progress.dart';
import 'package:tempo/features/habits/widgets/habit_card.dart';
import 'package:tempo/features/habits/widgets/habit_heatmap.dart';

import 'support/app_harness.dart';

Future<void> _seedThree(WidgetTester tester) => seedHabits(tester, [
      testHabit(id: 'a', name: 'Read', order: 0, done: lastDays(4)),
      testHabit(
        id: 'b',
        name: 'Water',
        order: 1,
        kind: HabitKind.quantitative,
        perDayTarget: 8,
        unitLabel: 'glasses',
        done: lastDays(2),
      ),
      testHabit(id: 'c', name: 'No sugar', order: 2, kind: HabitKind.negative),
    ]);

Future<void> _pumpHome(WidgetTester tester) =>
    pumpScreen(tester, const HomePage());

void main() {
  useEmptyStore();

  group('classic', () {
    testWidgets('builds every card', (tester) async {
      await _seedThree(tester);
      await _pumpHome(tester);

      expect(find.text('Read'), findsOneWidget);

      final cards = find.byType(HabitCard);
      for (var i = 0; i < cards.evaluate().length; i++) {
        final size = tester.getSize(cards.at(i));
        expect(size.height, greaterThan(70));
        expect(size.width, greaterThan(200));
      }

      await tester.scrollUntilVisible(
        find.text('No sugar'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('No sugar'), findsOneWidget);
    });

    testWidgets('stays focused on today: no history grids or view switcher',
        (tester) async {
      await _seedThree(tester);
      await _pumpHome(tester);

      expect(find.byType(HabitCard), findsNWidgets(3));
      expect(find.byType(HabitHeatmap), findsNothing);
      expect(find.text('Week'), findsNothing);
      expect(find.text('Month'), findsNothing);
      expect(find.text('Year'), findsNothing);
    });

    testWidgets('with no habits it offers to add one', (tester) async {
      await pumpScreen(tester, const HomePage());

      expect(find.byType(HabitCard), findsNothing);
      expect(find.text('Add habit'), findsOneWidget);
    });

    testWidgets('the collapse button is there to shrink the cards',
        (tester) async {
      await _seedThree(tester);
      await _pumpHome(tester);

      expect(find.byIcon(LucideIcons.chevronsDownUp), findsOneWidget);
      expect(find.byType(HabitHeatmap), findsNothing);
    });

    testWidgets('collapsed cards shrink and join into one block',
        (tester) async {
      await _seedThree(tester);
      await pumpScreen(
        tester,
        const HomePage(),
        settings: {'compactCards': true},
      );

      expect(find.byType(HabitHeatmap), findsNothing);
      expect(find.byIcon(LucideIcons.chevronsUpDown), findsOneWidget);

      final cards = tester.widgetList<HabitCard>(find.byType(HabitCard));
      expect(tester.getSize(find.byType(HabitCard).first).height, lessThan(80));
      expect(cards.first.corners!.topLeft.x, greaterThan(15));
      expect(cards.first.corners!.bottomLeft.x, lessThan(15));
      expect(cards.last.corners!.bottomLeft.x, greaterThan(15));
    });
  });

  testWidgets('a weekly habit shows its weekly completion as a ring',
      (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'w',
        name: 'Gym',
        interval: HabitInterval.weekly,
        targetFrequency: 3,
        done: [AppClock.today()],
      ),
      testHabit(id: 'd', name: 'Read'),
    ]);
    await pumpScreen(tester, const HomePage());

    expect(find.byType(WeeklyProgressRing), findsOneWidget);
    expect(find.text('33%'), findsOneWidget);
  });

  testWidgets('a weekly habit fades once its weekly target is met',
      (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'w',
        name: 'Gym',
        interval: HabitInterval.weekly,
        done: [AppClock.now()],
      ),
    ]);
    await pumpScreen(tester, const HomePage());

    expect(find.text('Done this week'), findsOneWidget);

    final fade = tester.widget<AnimatedOpacity>(
      find.descendant(
        of: find.byType(HabitCard),
        matching: find.byType(AnimatedOpacity),
      ),
    );
    expect(fade.opacity, 0.55);
  });

  testWidgets('holding the add button asks for a custom amount', (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'w',
        name: 'Water',
        kind: HabitKind.quantitative,
        perDayTarget: 8,
        unitLabel: 'glasses',
      ),
    ]);
    await pumpScreen(tester, const HomePage());

    final habits = tester.element(find.byType(HomePage)).read<HabitsController>();
    expect(habits.byId('w')!.completions, isEmpty);

    await tester.longPress(find.bySemanticsLabel(RegExp('Water')).last);
    await tester.pumpAndSettle();

    expect(find.text('Add amount'), findsOneWidget);

    await tester.tap(find.text('3').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 800));

    expect(habits.byId('w')!.completions.values.single.count, 3);
  });
}
