import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/core/database/local_store.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/features/habits/data/category.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/habit_form_page.dart';
import 'package:tempo/features/habits/pages/habits_page.dart';
import 'package:tempo/features/habits/state/categories_controller.dart';

import 'support/app_harness.dart';

void main() {
  useEmptyStore();

  testWidgets('every habit shows up, even those not due today', (tester) async {
    final otherDay = AppClock.today().weekday % 7 + 1;
    await seedHabits(tester, [
      testHabit(id: 'a', name: 'Run', order: 0),
      testHabit(
        id: 'b',
        name: 'Gym',
        order: 1,
        interval: HabitInterval.weekly,
        weeklyDays: [otherDay],
      ),
      testHabit(id: 'c', name: 'Read', order: 2, category: 'Study'),
    ]);

    await pumpScreen(tester, const HabitsPage());

    expect(find.text('Run'), findsOneWidget);
    expect(find.text('Gym'), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Daily'), findsNWidgets(2));
    expect(find.text('Study'), findsWidgets);
    expect(find.text('Uncategorized'), findsOneWidget);
  });

  testWidgets('the add button opens the habit form', (tester) async {
    await seedHabits(tester, [testHabit(id: 'a', name: 'Run')]);
    await pumpScreen(tester, const HabitsPage());

    await tester.tap(find.byIcon(LucideIcons.plus).last);
    await tester.pumpAndSettle();

    expect(find.byType(HabitFormPage), findsOneWidget);
  });

  testWidgets('long pressing a habit opens its actions', (tester) async {
    await seedHabits(tester, [testHabit(id: 'a', name: 'Run')]);
    await pumpScreen(tester, const HabitsPage());

    await tester.longPress(find.text('Run'));
    await tester.pumpAndSettle();

    expect(find.text('Edit habit'), findsOneWidget);
    expect(find.text('Reorder'), findsNothing);
    expect(find.text('Archive habit'), findsOneWidget);
  });

  testWidgets('the category sheet drags a group above another', (tester) async {
    await tester.runAsync(() async {
      await LocalStore.writeCategory(Category(
        id: 'c1',
        name: 'Fitness',
        color: const Color(0xFFFF9500),
        order: 0,
      ));
      await LocalStore.writeCategory(Category(
        id: 'c2',
        name: 'Learning',
        color: const Color(0xFF7C3AED),
        order: 1,
      ));
    });
    await seedHabits(tester, [
      testHabit(id: 'a', name: 'Run', category: 'Fitness'),
      testHabit(id: 'b', name: 'Read', category: 'Learning'),
    ]);
    await pumpScreen(tester, const HabitsPage());

    await tester.longPress(find.text('Fitness').first);
    await tester.pumpAndSettle();

    final handles = find.byIcon(LucideIcons.gripVertical);
    expect(handles, findsWidgets);

    final gesture = await tester.startGesture(tester.getCenter(handles.at(1)));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.up();
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(HabitsPage));
    final order = Provider.of<CategoriesController>(context, listen: false)
        .categories
        .map((category) => category.name)
        .toList();
    expect(order.indexOf('Learning'), lessThan(order.indexOf('Fitness')));
  });
}
