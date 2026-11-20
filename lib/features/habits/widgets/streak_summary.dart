import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/widgets/check_history.dart';
import 'package:tempo/features/habits/widgets/habit_heatmap.dart';
import 'package:tempo/core/express/express_motion.dart';
import 'package:tempo/core/express/express_shapes.dart';
import 'package:tempo/core/extensions/color_extensions.dart';

class StreakSummary extends StatelessWidget {
  const StreakSummary({super.key, required this.habit, required this.mode});

  final Habit habit;
  final HeatmapMode mode;

  String _format(BuildContext context, int value) => switch (habit.interval) {
        HabitInterval.weekly => context.l10n.count_weeks(value),
        HabitInterval.monthly => context.l10n.count_months(value),
        _ => context.l10n.count_days(value),
      };

  @override
  Widget build(BuildContext context) {
    final negative = habit.kind == HabitKind.negative;
    final (period, count) = periodTotal(context, habit, mode);
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (habit.tracking)
          Expanded(
            child: _StatBox(
              icon: LucideIcons.history,
              iconColor: habit.color.shownIn(context),
              shape: ExpressShape.cookie,
              label: context.l10n.last_check,
              value: lastCheckLabel(context, habit, withTime: false),
            ),
          )
        else ...[
        Expanded(
          child: _StatBox(
            icon: LucideIcons.flame,
            iconColor: habit.color.shownIn(context),
            shape: ExpressShape.cookie,
            label: context.l10n.current,
            value: _format(context, habit.currentStreak),
          ),
        ),
        const SizedBox(width: Express.groupGap),
        Expanded(
          child: _StatBox(
            icon: LucideIcons.trophy,
            iconColor: context.tokens.warning,
            shape: ExpressShape.gem,
            label: context.l10n.best,
            value: _format(context, habit.longestStreak),
          ),
        ),
        ],
        const SizedBox(width: Express.groupGap),
        Expanded(
          child: _StatBox(
            icon: negative ? LucideIcons.triangleAlert : LucideIcons.circleCheck,
            iconColor: negative ? context.tokens.danger : context.tokens.success,
            shape: ExpressShape.clover,
            label: period,
            value: '$count',
          ),
        ),
      ],
    );
    return IntrinsicHeight(child: row);
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.shape,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final ExpressShape shape;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: context.colors.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: context.tokens.muted),
            ),
          ],
        ),
      ),
    );
  }
}
