import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/theme/app_theme.dart';
import 'package:tempo/core/database/local_store.dart';
import 'package:tempo/core/utils/app_dirs.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/routing/app_navigator.dart';
import 'package:tempo/features/habits/data/completion.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/data/substep.dart';
import 'package:tempo/features/habits/state/categories_controller.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/l10n/app_localizations.dart';

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

late Directory _storeDir;

void useEmptyStore() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    _storeDir = await Directory.systemTemp.createTemp('streak_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, (call) async => _storeDir.path);
    forgetAppDataDir();
    await LocalStore.init();
  });

  tearDown(() async {
    await Hive.close().timeout(
      const Duration(seconds: 2),
      onTimeout: () => const <void>[],
    );
    try {
      _storeDir.deleteSync(recursive: true);
    } on FileSystemException {
      return;
    }
  });
}

Future<void> coldStart() async {
  await Hive.close();
  await LocalStore.init();
}

Habit testHabit({
  required String id,
  required String name,
  Color color = const Color(0xFF7C5CFF),
  int order = 0,
  HabitKind kind = HabitKind.positive,
  double perDayTarget = 1,
  String unitLabel = '',
  String category = '',
  List<DateTime> done = const [],
  int daysOld = 60,
  HabitInterval interval = HabitInterval.daily,
  int targetFrequency = 1,
  List<int> scheduleWeekdays = const [],
  List<int> weeklyDays = const [],
  List<int> restDays = const [],
  int startMinute = -1,
  int durationMinutes = 0,
  List<Substep> substeps = const [],
}) =>
    Habit(
      id: id,
      name: name,
      color: color,
      order: order,
      kind: kind,
      perDayTarget: perDayTarget,
      unitLabel: unitLabel,
      category: category,
      interval: interval,
      targetFrequency: targetFrequency,
      scheduleWeekdays: scheduleWeekdays,
      weeklyDays: weeklyDays,
      restDays: restDays,
      startMinute: startMinute,
      durationMinutes: durationMinutes,
      substeps: substeps,
      createdAt: AppClock.now().subtract(Duration(days: daysOld)),
      completions: {
        for (final day in done)
          day.dayKey: Completion(
            date: day.dayKey,
            hour: 9,
            count: kind == HabitKind.quantitative ? perDayTarget : 1,
          ),
      },
    );

List<DateTime> lastDays(int count) {
  final today = AppClock.now();
  return List.generate(count, (i) => today.subtract(Duration(days: i)));
}

Future<void> seedHabits(WidgetTester tester, List<Habit> habits) =>
    tester.runAsync(() async {
      for (final habit in habits) {
        await LocalStore.writeHabit(habit);
      }
    });

Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  bool minimal = false,
  Map<String, Object> settings = const {},
  ThemeMode themeMode = ThemeMode.dark,
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);

  await tester.runAsync(() async {
    await LocalStore.writeSetting('onboardingDone', true);
    await LocalStore.writeSetting('appStyle', minimal ? 1 : 0);
    for (final entry in settings.entries) {
      await LocalStore.writeSetting(entry.key, entry.value);
    }
  });

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsController()),
        ChangeNotifierProvider(create: (_) => CategoriesController()),
        ChangeNotifierProvider(create: (_) => HabitsController()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: AppNavigator.key,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: child!,
        ),
        home: screen,
      ),
    ),
  );

  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

Future<void> scrollToEnd(WidgetTester tester, {int drags = 10}) async {
  final list = find.byType(Scrollable).first;
  for (var i = 0; i < drags; i++) {
    await tester.drag(list, const Offset(0, -600), warnIfMissed: false);
    await tester.pumpAndSettle();
  }
}
