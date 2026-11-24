import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/home_page.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/habit_card.dart';
import 'package:tempo/features/habits/widgets/today_progress.dart';

import 'support/app_harness.dart';

void main() {
  useEmptyStore();

  testWidgets(
      'a week finished earlier is folded, locked and left out of '
      'today\'s progress', (tester) async {
    final today = AppClock.now().atMidnight;
    final weekStart = today.startOfWeek(DateTime.monday);
    if (today == weekStart) return;

    await seedHabits(tester, [
      testHabit(
        id: 'w',
        name: 'Gym',
        order: 0,
        interval: HabitInterval.weekly,
        done: [weekStart],
      ),
      testHabit(id: 'd', name: 'Read', order: 1),
    ]);
    await pumpScreen(tester, const HomePage());

    final progress = tester.widget<TodayProgress>(find.byType(TodayProgress));
    expect(progress.done, 0);
    expect(progress.total, 1);

    expect(find.text('Gym'), findsNothing);
    expect(find.text('Done this week (1)'), findsOneWidget);

    await tester.tap(find.text('Done this week (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Gym'), findsOneWidget);

    final habits =
        tester.element(find.byType(HomePage)).read<HabitsController>();
    final key = AppClock.today().dayKey;
    expect(habits.byId('w')!.completions.containsKey(key), isFalse);

    final button = find.descendant(
      of: find.widgetWithText(HabitCard, 'Gym'),
      matching: find.byIcon(LucideIcons.check),
    );
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(habits.byId('w')!.completions.containsKey(key), isFalse);
    expect(find.byType(TodayProgress), findsOneWidget);
  });

  testWidgets('a weekly habit finished today still counts for today',
      (tester) async {
    await seedHabits(tester, [
      testHabit(
        id: 'w',
        name: 'Gym',
        order: 0,
        interval: HabitInterval.weekly,
        done: [AppClock.today()],
      ),
      testHabit(id: 'd', name: 'Read', order: 1),
    ]);
    await pumpScreen(tester, const HomePage());

    final progress = tester.widget<TodayProgress>(find.byType(TodayProgress));
    expect(progress.done, 1);
    expect(progress.total, 2);

    expect(find.text('Gym'), findsOneWidget);
    expect(find.text('Done this week'), findsOneWidget);
    expect(find.text('Done this week (1)'), findsNothing);
  });
}
