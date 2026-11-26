import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/extensions/inset_extensions.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/core/icons/habit_glyph.dart';
import 'package:tempo/core/routing/app_navigator.dart';
import 'package:tempo/core/widgets/app_empty_state.dart';
import 'package:tempo/core/widgets/celebration_overlay.dart';
import 'package:tempo/core/widgets/entrance.dart';
import 'package:tempo/core/widgets/section_label.dart';
import 'package:tempo/core/widgets/glass.dart';
import 'package:tempo/features/habits/data/day_plan.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/habit_details_page.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/check_progress.dart';
import 'package:tempo/features/habits/widgets/day_timeline_parts.dart';
import 'package:tempo/features/habits/widgets/timeline_week_strip.dart';
import 'package:tempo/features/habits/widgets/unscheduled_day_dialog.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/core/extensions/color_extensions.dart';

const _entrance = Duration(milliseconds: 60);

class DayTimelinePage extends StatefulWidget {
  const DayTimelinePage({super.key});

  @override
  State<DayTimelinePage> createState() => _DayTimelinePageState();
}

class _DayTimelinePageState extends State<DayTimelinePage> {
  late DateTime _day = AppClock.today();
  late DateTime _today = _day;
  final _celebration = ValueNotifier(0);
  final _scrolled = ValueNotifier(false);
  int _direction = 0;
  int _flip = 0;
  Widget? _page;

  @override
  void dispose() {
    _celebration.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  bool get _isToday => _day.isSameDay(AppClock.today());

  DateTime _anchor(DateTime day) {
    final settings = context.read<SettingsController>();
    return settings.planMonth
        ? DateTime(day.year, day.month)
        : day.startOfWeek(settings.weekStart);
  }

  void _select(DateTime day) => setState(() {
        _direction = day.atMidnight.compareTo(_day).sign;
        if (_anchor(day) != _anchor(_day)) _flip++;
        _day = day.atMidnight;
      });

  void _shift(int by) {
    if (!context.read<SettingsController>().planMonth) {
      return _select(_day.addDays(by * 7));
    }
    final last = DateTime(_day.year, _day.month + by + 1, 0).day;
    _select(DateTime(_day.year, _day.month + by, _day.day.clamp(1, last)));
  }

  Future<void> _check(Habit habit) async {
    final controller = context.read<HabitsController>();
    if (!await confirmUnscheduledDay(context, habit: habit, date: _day)) return;

    final wasDone = habit.isCompletedOn(_day);
    if (habit.kind == HabitKind.quantitative) {
      await controller.addProgress(habit.id, _day, habit.incrementAmount);
    } else {
      await controller.toggle(habit.id, _day);
    }
    if (!mounted) return;

    final updated = controller.byId(habit.id);
    if (!wasDone &&
        !_day.isBefore(AppClock.today()) &&
        (updated?.isCompletedOn(_day) ?? false)) {
      _celebration.value++;
    }
  }

  Color _neighbourColor(DayPlan plan, int from, int step) {
    for (var i = from; i >= 0 && i < plan.slots.length; i += step) {
      final habit = plan.slots[i].habit;
      if (habit != null) return habit.color.shownIn(context);
    }
    return context.colors.primary;
  }

  List<Widget Function()> _rows(BuildContext context, DayPlan plan) {
    final rows = <Widget Function()>[];
    var index = 0;
    for (var i = 0; i < plan.slots.length; i++) {
      final slot = plan.slots[i];
      final habit = slot.habit;
      final at = index;
      rows.add(
        () => Entrance(
          index: at,
          delay: _entrance,
          child: habit == null
              ? TimelineGap(
                  minutes: slot.minutes,
                  from: _neighbourColor(plan, i - 1, -1),
                  to: _neighbourColor(plan, i + 1, 1),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: TimelineBlock(
                    habit: habit,
                    start: slot.start,
                    minutes: slot.minutes,
                    date: _day,
                    done: habit.isCompletedOn(_day),
                    onOpen: () => AppNavigator.push(
                      HabitDetailsPage(habitId: habit.id),
                      fade: true,
                    ),
                    onCheck: () => _check(habit),
                  ),
                ),
        ),
      );
      index++;
    }

    if (plan.anytime.isNotEmpty) {
      rows.add(() => const SizedBox(height: 22));
      rows.add(() => SectionLabel(context.l10n.day_timeline_anytime));
      for (final habit in plan.anytime) {
        final at = index;
        rows.add(
          () => Entrance(
            index: at,
            delay: _entrance,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _AnytimeRow(
                habit: habit,
                date: _day,
                done: habit.isCompletedOn(_day),
                onOpen: () => AppNavigator.push(
                  HabitDetailsPage(habitId: habit.id),
                  fade: true,
                ),
                onCheck: () => _check(habit),
              ),
            ),
          ),
        );
        index++;
      }
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    if (page != null && !TickerMode.valuesOf(context).enabled) return page;
    final today = AppClock.today();
    if (!today.isSameDay(_today)) {
      if (_anchor(today) != _anchor(_day)) _flip++;
      _direction = 0;
      _day = today;
      _today = today;
    }
    final habits = context.watch<HabitsController>().habits;
    final weekStart = context.watch<SettingsController>().weekStart;
    final plan = DayPlan.of(
      habits
          .where((h) =>
              !(context.watch<SettingsController>().hideTracking && h.tracking))
          .toList(),
      _day,
    );
    final rows = _rows(context, plan);
    final locale = Localizations.localeOf(context).toString();
    final first = _day.startOfWeek(weekStart);

    final style = context.watch<SettingsController>();
    final pushed = ModalRoute.of(context)?.canPop ?? false;
    final started = !_day.atMidnight.isBefore(style.startDate.atMidnight);

    return _page = Scaffold(
      appBar: AppBar(
        leading: !pushed
            ? null
            : IconButton(
                icon: const Icon(LucideIcons.chevronLeft),
                onPressed: () => AppNavigator.pop(),
              ),
        title: Text(DateFormat.yMMMM(locale).format(_day)),
        actions: [
          if (!_isToday)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: GlassIconButton(
                icon: LucideIcons.calendarCheck,
                tooltip: context.l10n.today,
                onTap: () => _select(AppClock.now()),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TimelineWeekStrip(
                first: first,
                selected: _day,
                habits: habits,
                direction: _direction,
                page: _flip,
                month: style.planMonth,
                onSelected: _select,
                onShift: _shift,
                onFold: () {
                  style.setPlanMonth(!style.planMonth);
                  setState(() {});
                },
              ),
              Expanded(
                child: NotificationListener<ScrollUpdateNotification>(
                  onNotification: (note) {
                    if (note.depth == 0 && note.metrics.axis == Axis.vertical) {
                      _scrolled.value = note.metrics.pixels > 2;
                    }
                    return false;
                  },
                  child: Stack(
                    children: [
                !started
                    ? AppEmptyState(
                        icon: LucideIcons.calendarClock,
                        title: context.l10n.start_date_begins(
                          DateFormat.yMMMd(locale).format(style.startDate),
                        ),
                        message: context.l10n.start_date_desc,
                      )
                    : plan.isEmpty
                    ? AppEmptyState(
                        icon: LucideIcons.calendarClock,
                        title: context.l10n.day_timeline_empty,
                        message: context.l10n.day_timeline_empty_sub,
                      )
                    : CustomScrollView(
                        key: ValueKey(_day.epochDay),
                        slivers: [
                          SliverPadding(
                            padding: context.pagePadding(
                              16,
                              8,
                              16,
                              pushed ? 28 : 148,
                            ),
                            sliver: SliverMainAxisGroup(
                              slivers: [
                                SliverList.builder(
                                  itemCount: rows.length,
                                  itemBuilder: (context, i) => rows[i](),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      HeaderBlur(scrolled: _scrolled, height: 30),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: ValueListenableBuilder<int>(
                valueListenable: _celebration,
                builder: (context, trigger, _) =>
                    CelebrationOverlay(trigger: trigger),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnytimeRow extends StatelessWidget {
  const _AnytimeRow({
    required this.habit,
    required this.date,
    required this.done,
    required this.onOpen,
    required this.onCheck,
  });

  final Habit habit;
  final DateTime date;
  final bool done;
  final VoidCallback onOpen;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;

    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(
              alpha: done ? 0.35 : 0.6,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: habit.color.shownIn(context).withValues(alpha: done ? 0.5 : 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: HabitGlyph(
                  glyph: habit.icon,
                  color: done ? scheme.surface : habit.color.shownIn(context),
                  size: 18,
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
                    color: done ? context.tokens.muted : scheme.onSurface,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: context.tokens.muted,
                  ),
                ),
              ),
              if (WeeklyProgressRing.appliesTo(habit)) ...[
                const SizedBox(width: 8),
                WeeklyProgressRing(habit: habit, date: date, size: 30),
              ],
              const SizedBox(width: 10),
              TimelineCheck(
                habit: habit,
                date: date,
                done: done,
                onTap: onCheck,
              ),
            ],
          ),
            ],
          ),
        ),
      ),
    );
  }
}
