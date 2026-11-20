import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/extensions/inset_extensions.dart';
import 'package:tempo/core/i18n/date_labels.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/core/widgets/stat_columns.dart';
import 'package:tempo/core/widgets/app_empty_state.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/quant_stats_page.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/saved_money.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/features/statistics/data/habit_stats.dart';
import 'package:tempo/features/statistics/data/period_stats.dart';
import 'package:tempo/features/statistics/widgets/consistency_period.dart';
import 'package:tempo/features/statistics/widgets/stat_charts.dart';
import 'package:tempo/features/statistics/widgets/statistics_filters.dart';
import 'package:tempo/features/statistics/widgets/stat_donut.dart';
import 'package:tempo/features/statistics/widgets/stat_gauge.dart';
import 'package:tempo/features/statistics/widgets/period_totals.dart';
import 'package:tempo/features/statistics/widgets/stat_kit.dart';
import 'package:tempo/features/statistics/widgets/stat_line_charts.dart';
import 'package:tempo/features/statistics/widgets/year_heatmap.dart';
import 'package:tempo/core/widgets/glass.dart';
import 'package:tempo/core/extensions/color_extensions.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  int _year = AppClock.now().year;
  StatsPeriod _period = StatsPeriod.year;
  int _weekOffset = 0;
  int _monthOffset = 0;
  String? _habitId;
  final _scrolled = ValueNotifier(false);

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  ({List<Habit> habits, String? id, int year})? _statsKey;
  HabitStats _stats = HabitStats.empty;

  @visibleForTesting
  HabitStats get debugStats => _stats;

  HabitStats _statsFor(List<Habit> scoped, List<Habit> all) {
    if (!TickerMode.valuesOf(context).enabled) return _stats;
    final key = (habits: all, id: _habitId, year: _year);
    if (_statsKey != key) {
      _statsKey = key;
      if (HabitStats.isLight(scoped)) {
        _stats = HabitStats.compute(scoped, _year);
      } else {
        HabitStats.inBackground(scoped, _year).then((stats) {
          if (mounted && _statsKey == key) setState(() => _stats = stats);
        });
      }
    }
    return _stats;
  }

  String _rangeLabel(String locale, DateTime start, DateTime end) {
    final format = DateFormat.MMMd(locale);
    return '${format.format(start)} – ${format.format(end)}';
  }

  List<Widget> _periodView(
    BuildContext context, {
    required List<Habit> all,
    required List<Habit> scoped,
    required Color accent,
    required DateTime start,
    required DateTime end,
    required int weekStart,
    required String locale,
    required bool weekly,
  }) {
    final stats = PeriodStats.compute(scoped, start, end);
    final List<double> values;
    final String Function(int) label;
    if (weekly) {
      final names = WeekdayLabels.narrowFrom(locale, weekStart);
      values = [
        for (var i = 0; i < 7; i++)
          (stats.dailyCounts[start.addDays(i).dayKey] ?? 0).toDouble(),
      ];
      label = (index) => names[index % 7];
    } else {
      final days = DateTime(start.year, start.month + 1, 0).day;
      values = [
        for (var i = 0; i < days; i++)
          (stats.dailyCounts[DateTime(start.year, start.month, i + 1).dayKey] ??
                  0)
              .toDouble(),
      ];
      label = (index) =>
          index == 0 || (index + 1) % 5 == 0 ? '${index + 1}' : '';
    }

    return [
      StatReveal(
        child: StatCard(
          title: context.l10n.daily_completions,
          icon: LucideIcons.calendarCheck,
          color: accent,
          child: stats.total > 0
              ? ValueBars(
                  values: values,
                  color: accent,
                  label: label,
                  tooltip: (value) => '${value.round()}',
                  barWidth: weekly ? 12 : 5.5,
                )
              : _ChartPlaceholder(text: context.l10n.not_enough_data),
        ),
      ),
      const SizedBox(height: 16),
      StatReveal(
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: MiniStat(
                  icon: LucideIcons.hash,
                  color: accent,
                  value: '${stats.total}',
                  label: context.l10n.completions,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MiniStat(
                  icon: LucideIcons.calendarCheck,
                  color: context.tokens.success,
                  value: '${stats.activeDays}',
                  label: context.l10n.active_days,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      StatReveal(
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: MiniStat(
                  icon: LucideIcons.percent,
                  color: context.tokens.info,
                  value: stats.rate == null ? '—' : '${stats.rate}%',
                  label: context.l10n.completion_rate,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MiniStat(
                  icon: LucideIcons.sparkles,
                  color: context.tokens.warning,
                  value: '${stats.perfectDays}',
                  label: context.l10n.perfect_days,
                ),
              ),
            ],
          ),
        ),
      ),
      if (_habitId == null && all.length > 1) ...[
        const SizedBox(height: 16),
        StatReveal(
          child: _RankingCard(
            accent: accent,
            entries: _ranking(context, all, stats.perHabit, limit: all.length),
          ),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(context.l10n.statistics),
      ),
      body: Stack(
        children: [
          NotificationListener<ScrollUpdateNotification>(
        onNotification: (note) {
          if (note.depth == 0 && note.metrics.axis == Axis.vertical) {
            _scrolled.value = note.metrics.pixels > 2;
          }
          return false;
        },
        child: Consumer<HabitsController>(
        builder: (context, controller, _) {
          final all = controller.habits;
          if (all.isEmpty) {
            return AppEmptyState(
              icon: LucideIcons.chartColumn,
              title: context.l10n.no_data_yet,
              message: context.l10n.stats_empty,
            );
          }

          if (_habitId != null && controller.byId(_habitId!) == null) {
            _habitId = null;
          }
          final scoped = _habitId == null
              ? HabitStats.counted(all)
              : [controller.byId(_habitId!)!];
          final accent =
              _habitId == null ? context.colors.primary : scoped.first.color;
          final stats =
              _period == StatsPeriod.year ? _statsFor(scoped, all) : _stats;
          final currentYear = AppClock.now().year;
          final today = AppClock.today();
          final weekStart = context.watch<SettingsController>().weekStart;
          final weekBegin =
              today.startOfWeek(weekStart).addDays(7 * _weekOffset);
          final monthBegin = DateTime(today.year, today.month + _monthOffset, 1);
          final locale = Localizations.localeOf(context).languageCode;

          return ListView(
            padding: context.pagePadding(
              16,
              8 + MediaQuery.paddingOf(context).top,
              16,
              104,
            ),
            children: spanned(context, [
              PeriodSelector(
                options: [
                  context.l10n.week,
                  context.l10n.month,
                  context.l10n.year,
                ],
                index: _period.index,
                onChanged: (index) =>
                    setState(() => _period = StatsPeriod.values[index]),
              ),
              const SizedBox(height: 16),
              HabitFilter(
                habits: all,
                selected: _habitId,
                onSelected: (id) => setState(() => _habitId = id),
              ),
              const SizedBox(height: 16),
              if (_period == StatsPeriod.week) ...[
                PeriodNavigator(
                  label: _rangeLabel(locale, weekBegin, weekBegin.addDays(6)),
                  canGoForward: _weekOffset < 0,
                  onChanged: (delta) => setState(() {
                    final next = _weekOffset + delta;
                    _weekOffset = next > 0 ? 0 : next;
                  }),
                ),
                const SizedBox(height: 16),
                ..._periodView(
                  context,
                  all: all,
                  scoped: scoped,
                  accent: accent,
                  start: weekBegin,
                  end: weekBegin.addDays(6),
                  weekStart: weekStart,
                  locale: locale,
                  weekly: true,
                ),
              ] else if (_period == StatsPeriod.month) ...[
                PeriodNavigator(
                  label: DateFormat.yMMMM(locale).format(monthBegin),
                  canGoForward: _monthOffset < 0,
                  onChanged: (delta) => setState(() {
                    final next = _monthOffset + delta;
                    _monthOffset = next > 0 ? 0 : next;
                  }),
                ),
                const SizedBox(height: 16),
                ..._periodView(
                  context,
                  all: all,
                  scoped: scoped,
                  accent: accent,
                  start: monthBegin,
                  end: DateTime(monthBegin.year, monthBegin.month + 1, 0),
                  weekStart: weekStart,
                  locale: locale,
                  weekly: false,
                ),
              ] else ...[
              YearNavigator(
                year: _year,
                canGoForward: _year < currentYear,
                onChanged: (delta) => setState(() => _year += delta),
              ),
              const SizedBox(height: 16),
              StatReveal(
                child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: YearHeatmap(
                    year: _year,
                    dailyCounts: stats.dailyCounts,
                    maxCount: scoped.length,
                    color: accent,
                    habit: _habitId == null ? null : scoped.first,
                  ),
                ),
                ),
              ),
              const SpanEnd(),
              const SizedBox(height: 16),
              StatReveal(
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: MiniStat(
                          icon: LucideIcons.hash,
                          color: accent,
                          value: '${stats.total}',
                          label: context.l10n.completions,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: MiniStat(
                          icon: LucideIcons.trophy,
                          color: context.tokens.success,
                          value: '${stats.bestStreak}',
                          label: context.l10n.best_streak,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              StatReveal(
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: MiniStat(
                          icon: LucideIcons.flame,
                          color: context.tokens.warning,
                          value: '${stats.currentStreak}',
                          label: context.l10n.current_streak,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: MiniStat(
                          icon: LucideIcons.percent,
                          color: context.tokens.info,
                          value: '${stats.monthRate}%',
                          label: context.l10n.completion_rate,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              StatReveal(
                child: StatCard(
                  title: context.l10n.times_completed,
                  icon: LucideIcons.circleCheckBig,
                  color: accent,
                  child: PeriodTotals(
                    stats: stats,
                    year: _year,
                    color: accent,
                  ),
                ),
              ),
              if (scoped.length == 1 && showsMoney(scoped.first)) ...[
                const SizedBox(height: 12),
                StatReveal(child: SavedMoneyStats(habit: scoped.first)),
              ],
              if (scoped.length == 1 &&
                  scoped.first.kind == HabitKind.quantitative) ...[
                const SizedBox(height: 12),
                StatReveal(child: QuantStatsRow(habit: scoped.first)),
              ],
              const SizedBox(height: 16),
              StatReveal(
                child: _PerfectStreakCard(
                  streak: stats.perfectStreak,
                  best: stats.bestPerfectStreak,
                  color: accent,
                ),
              ),
              const SizedBox(height: 24),
              _TrendCard(stats: stats, color: accent),
              const SizedBox(height: 16),
              StatReveal(
                child: StatCard(
                  title: context.l10n.completions_per_month,
                  icon: LucideIcons.chartSpline,
                  color: accent,
                  child: stats.total > 0
                      ? MonthlyLine(
                          key: ValueKey('monthly-$_year-$_habitId'),
                          values: stats.monthly,
                          color: accent,
                          year: _year,
                        )
                      : _ChartPlaceholder(text: context.l10n.not_enough_data),
                ),
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: StatCard(
                        title: context.l10n.completion_rate_short,
                        icon: LucideIcons.target,
                        color: accent,
                        child: Center(
                          child: _ConsistencyCard(stats: stats, color: accent),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatCard(
                        title: context.l10n.when_best,
                        icon: LucideIcons.calendarDays,
                        color: accent,
                        child: WeekdayBars(
                          values: stats.weekday,
                          color: accent,
                          height: 150,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              StatReveal(
                child: StatCard(
                  title: context.l10n.completion_time,
                  icon: LucideIcons.clock,
                  color: accent,
                  child: stats.hourSamples >= 5
                      ? HourArea(values: stats.hours, color: accent)
                      : _ChartPlaceholder(text: context.l10n.not_enough_data),
                ),
              ),

              if (_habitId == null && all.length > 1) ...[
                const SizedBox(height: 16),
                StatReveal(
                  child: StatCard(
                    title: context.l10n.by_habit,
                    icon: LucideIcons.chartPie,
                    color: accent,
                    child: HabitDonut(
                      entries: _ranking(context, all, stats.perHabit),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                StatReveal(
                  child: _RankingCard(
                    accent: accent,
                    entries: _ranking(
                      context,
                      all,
                      stats.perHabit,
                      limit: all.length,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              StatReveal(
                child: _SecondaryStats(stats: stats, accent: accent),
              ),
              ],
            ]),
          );
        },
        ),
      ),
          HeaderBlur(
            scrolled: _scrolled,
            height: MediaQuery.paddingOf(context).top + kToolbarHeight * 2 + 40,
          ),
        ],
      ),
    );
  }
}

List<({String name, Color color, int count})> _ranking(
  BuildContext context,
  List<Habit> habits,
  Map<String, int> perHabit, {
  int limit = 5,
}) {
  final ranked = [
    for (final habit in habits)
      (
        name: habit.name,
        color: habit.color.shownIn(context),
        count: perHabit[habit.id] ?? 0,
      ),
  ]..sort((a, b) => b.count.compareTo(a.count));
  return ranked.take(limit).where((e) => e.count > 0).toList();
}

class _RankingCard extends StatefulWidget {
  const _RankingCard({required this.entries, required this.accent});

  final List<({String name, Color color, int count})> entries;
  final Color accent;

  @override
  State<_RankingCard> createState() => _RankingCardState();
}

class _RankingCardState extends State<_RankingCard> {
  static const _collapsed = 5;

  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    final shown = _expanded ? entries : entries.take(_collapsed).toList();

    return StatCard(
      title: context.l10n.ranking,
      icon: LucideIcons.listOrdered,
      color: widget.accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: HabitRanking(
              key: ValueKey(shown.length),
              entries: shown,
            ),
          ),
          if (entries.length > _collapsed)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  foregroundColor: widget.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  _expanded ? context.l10n.see_less : context.l10n.see_more,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.stats, required this.color});

  final HabitStats stats;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final start = AppClock.today().subtract(
          const Duration(days: HabitStats.window - 1),
        );
    return StatCard(
      title: context.l10n.streak_evolution,
      icon: LucideIcons.trendingUp,
      color: color,
      child: TrendChart(
        key: const ValueKey('streak'),
        values: stats.streakSeries,
        color: color,
        startDate: start,
      ),
    );
  }
}

class _SecondaryStats extends StatelessWidget {
  const _SecondaryStats({required this.stats, required this.accent});

  final HabitStats stats;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final months = DateFormat.MMMM(
      Localizations.localeOf(context).toString(),
    );
    final bestMonth = stats.total == 0
        ? '—'
        : months.format(DateTime(2024, stats.bestMonth + 1));

    Widget cell(Widget child) => Expanded(child: child);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.overview.toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
            color: context.tokens.muted,
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cell(
                MiniStat(
                  value: '${stats.activeDays}',
                  label: context.l10n.active_days,
                  icon: LucideIcons.calendarCheck,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              cell(
                MiniStat(
                  value: '${stats.perfectDays}',
                  label: context.l10n.perfect_days,
                  icon: LucideIcons.sparkles,
                  color: context.tokens.success,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cell(
                MiniStat(
                  value: stats.perWeek.toStringAsFixed(1),
                  label: context.l10n.per_week,
                  icon: LucideIcons.repeat2,
                  color: context.tokens.info,
                ),
              ),
              const SizedBox(width: 12),
              cell(
                MiniStat(
                  value: bestMonth,
                  label: context.l10n.best_month,
                  icon: LucideIcons.calendarRange,
                  color: context.tokens.warning,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PerfectStreakCard extends StatelessWidget {
  const _PerfectStreakCard({
    required this.streak,
    required this.best,
    required this.color,
  });

  final int streak;
  final int best;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = streak > 0
        ? context.l10n.streak_on('$streak')
        : context.l10n.streak_off;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.06)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.perfect_streak.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: context.tokens.muted,
                  ),
                ),
              ),
              if (best > streak) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    '${context.l10n.best_streak}  $best',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: context.tokens.muted,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConsistencyCard extends StatelessWidget {
  const _ConsistencyCard({required this.stats, required this.color});

  final HabitStats stats;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final period = consistencyPeriodOf(context);
    final value = stats.consistencyOver(period);
    return ConsistencyGauge(
      percent: value.now,
      color: color,
      caption: consistencyChange(context, value) ?? '',
      size: 130,
      footer: Semantics(
        button: true,
        child: InkWell(
          onTap: () => pickConsistencyPeriod(context),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      consistencyCaption(context, period),
                      style: statLabel(context).copyWith(color: color),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(LucideIcons.chevronDown, size: 14, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChartPlaceholder extends StatelessWidget {
  const _ChartPlaceholder({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 120),
      child: AppEmptyState(
        icon: LucideIcons.sparkles,
        title: text,
        compact: true,
      ),
    );
  }
}

