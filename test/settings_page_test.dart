import 'package:flutter_test/flutter_test.dart';
import 'package:tempo/core/database/local_store.dart';
import 'package:tempo/features/settings/pages/settings_page.dart';

import 'support/app_harness.dart';

void main() {
  useEmptyStore();

  testWidgets('clearing progress keeps the habits and drops everything logged',
      (tester) async {
    await seedHabits(tester, [
      testHabit(id: 'a', name: 'Read', order: 0, done: lastDays(5)),
      testHabit(id: 'b', name: 'Water', order: 1, done: lastDays(3)),
    ]);

    await tester.runAsync(LocalStore.clearProgress);

    final habits = LocalStore.readHabits();
    expect(habits.length, 2);
    expect(habits['a']!.name, 'Read');
    expect(habits['a']!.completions, isEmpty);
    expect(habits['b']!.completions, isEmpty);
  });

  testWidgets('settings lists the three sections', (tester) async {
    await pumpScreen(tester, const SettingsPage());

    expect(find.byType(ClassicSettingsPage), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Data'), findsOneWidget);

    await scrollToEnd(tester);
  });
}
