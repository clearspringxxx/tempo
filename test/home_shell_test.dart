import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tempo/app/home_shell.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/features/habits/pages/habit_details_page.dart';
import 'package:tempo/features/habits/pages/habits_page.dart';
import 'package:tempo/features/habits/pages/home_page.dart';
import 'package:tempo/features/settings/pages/settings_page.dart';
import 'package:tempo/features/statistics/pages/statistics_page.dart';

import 'support/app_harness.dart';

void main() {
  useEmptyStore();

  testWidgets('classic holds the tabs and the floating bar',
      (tester) async {
    await seedHabits(tester, [
      testHabit(id: 'a', name: 'Read', done: lastDays(5)),
    ]);
    await pumpScreen(tester, const HomeShell());

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('Today'), findsWidgets);

    await tester.tap(find.byIcon(LucideIcons.listChecks).last);
    await tester.pumpAndSettle();
    expect(find.byType(HabitsPage), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.chartColumn).last);
    await tester.pumpAndSettle();
    expect(find.text('Stats'), findsOneWidget);
    expect(find.byType(StatisticsPage), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.settings).last);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('the stats tab only does its counting once it is opened',
      (tester) async {
    await seedHabits(tester, [
      testHabit(id: 'a', name: 'Read', done: lastDays(5)),
    ]);
    await pumpScreen(tester, const HomeShell());
    await tester.pumpAndSettle();

    expect(
      find.byType(StatisticsPage, skipOffstage: false),
      findsNothing,
      reason: 'no se construye hasta abrirla',
    );

    await tester.tap(find.byIcon(LucideIcons.chartColumn).last);
    await tester.pumpAndSettle();
    final page = tester.state<State<StatisticsPage>>(
      find.byType(StatisticsPage),
    ) as dynamic;
    expect(page.debugStats.total, 5, reason: 'cuenta al abrirla');
  });

  testWidgets('swiping no longer jumps to another tab', (tester) async {
    await seedHabits(tester, [testHabit(id: 'a', name: 'Read')]);
    await pumpScreen(tester, const HomeShell());

    await tester.fling(find.byType(HomePage), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('the second chance notice waits and opens the habit',
      (tester) async {
    final today = AppClock.today();
    await seedHabits(tester, [
      testHabit(
        id: 'a',
        name: 'Read',
        done: [for (var i = 2; i <= 32; i++) today.addDays(-i)],
      ),
    ]);
    await pumpScreen(tester, const HomeShell());
    await tester.pumpAndSettle();

    final notice = find.textContaining('Read');
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    await tester.tap(
      find.descendant(of: find.byType(SnackBar), matching: notice),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HabitDetailsPage), findsOneWidget);
  });
}
