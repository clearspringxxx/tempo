import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/extensions/color_extensions.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/features/habits/data/habit.dart';

/// Prominent card that opens the day every habit's history begins.
class StartDateCard extends StatelessWidget {
  const StartDateCard({
    super.key,
    required this.start,
    required this.onTap,
  });

  final DateTime start;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final locale = Localizations.localeOf(context).toString();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Semantics(
        button: true,
        child: Material(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      LucideIcons.calendarDays,
                      size: 22,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.start_date,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: context.tokens.muted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          DateFormat.yMMMMd(locale).format(start),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: context.tokens.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder card for a habit whose start day has not arrived yet.
class UpcomingHabitCard extends StatelessWidget {
  const UpcomingHabitCard({
    super.key,
    required this.habit,
    required this.days,
    required this.onTap,
  });

  final Habit habit;
  final int days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final accent = habit.color.shownIn(context);
    return Semantics(
      button: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      LucideIcons.lock,
                      size: 16,
                      color: context.tokens.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    habit.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.tokens.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        context.l10n.start_date_not_yet,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.tokens.muted,
                        ),
                      ),
                      if (days > 0)
                        Text(
                          context.l10n.start_date_days_left(days),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: context.tokens.muted.withValues(alpha: 0.8),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-page list used by Today and Plan while the start day is still ahead.
class UpcomingHabitList extends StatelessWidget {
  const UpcomingHabitList({
    super.key,
    required this.habits,
    required this.start,
    required this.onOpen,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 148),
  });

  final List<Habit> habits;
  final DateTime start;
  final ValueChanged<Habit> onOpen;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final today = AppClock.today();
    final days = start.atMidnight.difference(today.atMidnight).inDays;
    final locale = Localizations.localeOf(context).toString();
    return ListView(
      padding: padding,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.calendarClock,
                  size: 17, color: context.tokens.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.l10n.start_date_begins(
                    DateFormat.yMMMd(locale).format(start),
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.tokens.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final habit in habits)
          UpcomingHabitCard(
            habit: habit,
            days: days,
            onTap: () => onOpen(habit),
          ),
      ],
    );
  }
}
