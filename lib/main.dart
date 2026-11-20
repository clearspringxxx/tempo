import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/startup_failure.dart';
import 'package:tempo/app/streak_app.dart';
import 'package:tempo/core/database/local_store.dart';
import 'package:tempo/core/utils/app_dirs.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/routing/app_navigator.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/habit_details_page.dart';
import 'package:tempo/features/habits/state/categories_controller.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/day_actions_sheet.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/features/statistics/pages/statistics_page.dart';
import 'package:tempo/services/folder_sync.dart';
import 'package:tempo/services/image_cleanup_service.dart';
import 'package:tempo/services/notification_service.dart';
import 'package:tempo/core/shortcuts/app_shortcuts.dart';
import 'package:tempo/services/portable_traces.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await _startup();
  } catch (e, s) {
    debugPrint('Tempo could not start: $e');
    debugPrintStack(stackTrace: s);
    runApp(
      StartupFailure(
        error: '$e',
        logPath: _writeStartupLog(e, s),
        blocked: _blockedByWindows(e),
      ),
    );
    return;
  }
  _run();
}

Future<AppExitResponse> _leaveNoTrace() async {
  try {
    await NotificationService().cancelAll();
    await PortableTraces.clear(NotificationService.windowsAppId);
  } catch (e) {
    debugPrint('Could not clear what the portable app left: $e');
  }
  return AppExitResponse.exit;
}

bool _blockedByWindows(Object error) =>
    Platform.isWindows &&
    error is FileSystemException &&
    error.osError?.errorCode == 5;

String? _writeStartupLog(Object error, StackTrace stack) {
  if (isMobile) return null;
  try {
    final file = File('${Directory.systemTemp.path}/streak_startup_error.txt');
    file.writeAsStringSync('${DateTime.now()}\n$error\n\n$stack');
    return file.path;
  } catch (_) {
    return null;
  }
}

Future<void> _startup() async {
  if (isMobile) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  await initializeDateFormatting();
  await LocalStore.init();
  AppClock.cutoffHour = LocalStore.setting('dayCutoff', 0);
  Habit.secondChances = LocalStore.setting('secondChances', true);
  await FolderSync.pull();
  unawaited(ImageCleanupService.run());

  NotificationService.onOpenHabit = _openHabit;
  NotificationService.onHabitsChanged = _reloadHabits;
  try {
    await NotificationService().initialize();
  } catch (e, s) {
    debugPrint('Startup init (notifications/widget) failed: $e\n$s');
  }
  if (isPortable) AppLifecycleListener(onExitRequested: _leaveNoTrace);

  _appChannel.setMethodCallHandler((call) async {
    if (call.method == 'openHabit') {
      final id = call.arguments as String?;
      if (id != null) _openHabit(id);
    }
    if (call.method == 'openPage') {
      final page = call.arguments as String?;
      if (page != null) _openPage(page);
    }
    if (call.method == 'link') {
      final link = Uri.tryParse(call.arguments as String? ?? '');
      final context = AppNavigator.key.currentContext;
      if (link == null || context == null) throw StateError('No app to take the link');
      await context.read<HabitsController>().applyLink(link);
    }
    return null;
  });

  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final pending = NotificationService().pendingHabitId;
    if (pending != null) {
      NotificationService().pendingHabitId = null;
      NotificationService.openFromPayload(pending);
    }
    if (isMobile) {
      final launched =
          await _appChannel.invokeMethod<String>('consumeLaunchHabit');
      if (launched != null) _openHabit(launched);
      final page = await _appChannel.invokeMethod<String>('consumeLaunchPage');
      if (page != null) _openPage(page);
    }
  });
}

void _run() {
  AppShortcuts.install();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsController()),
        ChangeNotifierProvider(create: (_) => CategoriesController()),
        ChangeNotifierProvider(
          create: (context) {
            final controller = HabitsController();
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => controller.rescheduleReminders(),
            );
            return controller;
          },
        ),
      ],
      child: const StreakApp(),
    ),
  );
}

const _appChannel = MethodChannel('streak/app_icon');

void _openHabit(String habitId) {
  AppNavigator.push(HabitDetailsPage(habitId: habitId), fade: true);
}

void _reloadHabits() {
  AppNavigator.key.currentContext?.read<HabitsController>().reload();
}

void _openPage(String page) {
  if (page == 'stats') AppNavigator.push(const StatisticsPage(), fade: true);
  if (page.startsWith('day:')) _openDay(page.substring(4));
}

void _openDay(String target) {
  final split = target.lastIndexOf(':');
  final context = AppNavigator.key.currentContext;
  if (split <= 0 || context == null) return;
  final habit = context.read<HabitsController>().byId(target.substring(0, split));
  if (habit == null) return;
  showDayActionsSheet(
    context,
    habit: habit,
    date: parseDayKey(target.substring(split + 1)),
  );
}
