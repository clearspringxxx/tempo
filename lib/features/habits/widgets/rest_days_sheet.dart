import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/i18n/date_labels.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/core/widgets/sheet_type.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/minimal_form_fields.dart';

String restDaysSummary(BuildContext context, Habit habit) {
  final days = [...habit.restDays]
    ..sort((a, b) =>
        (a - Habit.weekStart + 7) % 7 - (b - Habit.weekStart + 7) % 7);
  if (days.isEmpty) return context.l10n.off;
  final labels = WeekdayLabels.shortMonFirst(
    Localizations.localeOf(context).languageCode,
  );
  return days.map((day) => labels[day - 1]).join(', ');
}

Future<void> showRestDaysSheet(
  BuildContext context, {
  required Habit habit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _RestDaysSheet(habitId: habit.id),
  );
}

class _RestDaysSheet extends StatelessWidget {
  const _RestDaysSheet({required this.habitId});

  final String habitId;

  @override
  Widget build(BuildContext context) {
    final habit = context.watch<HabitsController>().byId(habitId);
    if (habit == null) return const SizedBox.shrink();

    final accent = context.tokens.info;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.armchair, size: 22, color: accent),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    context.l10n.rest_days,
                    style: sheetTitleStyle(context, size: 18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              context.l10n.rest_days_desc,
              style: sheetBodyStyle(context, size: 13),
            ),
            const SizedBox(height: 18),
            CompactWeekdays(
              selected: habit.restDays,
              accent: accent,
              onChanged: (days) {
                context.read<HabitsController>().setRestDays(habit.id, days);
              },
            ),
          ],
        ),
      ),
    );
  }
}
