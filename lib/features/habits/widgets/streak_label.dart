import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/widgets/check_history.dart';
import 'package:tempo/features/habits/widgets/habit_heatmap.dart';

IconData habitMarkIcon(Habit habit) =>
    habit.tracking ? LucideIcons.hash : LucideIcons.flame;

String habitMarkLabel(BuildContext context, Habit habit) {
  if (habit.tracking) return trackedLabel(context, habit);
  if (habit.hasCleanGoal && habit.currentStreak < habit.cleanGoal) {
    return '${habit.currentStreak}/${habit.cleanGoal}';
  }
  return streakLabel(context, habit);
}

String trackedLabel(BuildContext context, Habit habit) {
  final (_, count) = periodTotal(context, habit, HeatmapMode.week);
  return context.l10n.tracked_week(count);
}

String streakLabel(BuildContext context, Habit habit) {
  final value = '${habit.currentStreak}';
  return switch (habit.interval) {
    HabitInterval.weekly => context.l10n.streak_unit_week(value),
    HabitInterval.monthly => context.l10n.streak_unit_month(value),
    _ => value,
  };
}
