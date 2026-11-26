import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:tempo/core/shortcuts/app_shortcuts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/core/widgets/fold_header.dart';
import 'package:tempo/core/routing/app_navigator.dart';
import 'package:tempo/core/utils/responsive.dart';
import 'package:tempo/core/widgets/app_empty_state.dart';
import 'package:tempo/core/widgets/celebration_overlay.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/habit_details_page.dart';
import 'package:tempo/features/habits/pages/habit_form_page.dart';
import 'package:tempo/features/habits/state/categories_controller.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/category_chip_bar.dart';
import 'package:tempo/features/habits/widgets/classic_habit_list.dart';
import 'package:tempo/features/habits/widgets/daily_quote.dart';
import 'package:tempo/features/habits/widgets/habit_actions.dart';
import 'package:tempo/features/habits/widgets/today_filter_sheet.dart';
import 'package:tempo/features/habits/widgets/relapse_dialog.dart';
import 'package:tempo/features/habits/widgets/slot_transition.dart';
import 'package:tempo/features/habits/widgets/today_progress.dart';
import 'package:tempo/features/habits/widgets/unscheduled_day_dialog.dart';
import 'package:tempo/features/habits/widgets/upcoming_habits.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/extensions/inset_extensions.dart';
import 'package:tempo/core/widgets/glass.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

const _sinkDelay = Duration(milliseconds: 2500);

class _HomePageState extends State<HomePage> with ShortcutHost {
  @override
  Map<AppShortcut, VoidCallback> get shortcuts => {
        AppShortcut.create: () => AppNavigator.push(
              const HabitFormPage(),
              fullscreenDialog: true,
            ),
      };

  final _confetti = ValueNotifier(0);
  final _scrolled = ValueNotifier(false);
  String? _category;
  String _search = '';

  final Map<String, bool> _frozen = {};
  final Set<String> _leaving = {};
  List<Habit> _visible = const [];
  bool _peek = false;
  bool _peekSettled = false;
  Set<String> _peeked = const {};
  final Map<String, Timer> _timers = {};
  Offset? _clickAt;
  DateTime _clickedAt = DateTime(0);

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_trackClick);
    final settings = context.read<SettingsController>();
    if (settings.todayCategory.isNotEmpty) _category = settings.todayCategory;
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_trackClick);
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _confetti.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  void _pickCategory(String? category) {
    setState(() => _category = category);
    context.read<SettingsController>().setTodayCategory(category ?? '');
  }

  void _openFilter() {
    showTodayFilterSheet(
      context,
      query: _search,
      onQuery: (value) => setState(() => _search = value),
    );
  }

  void _celebrate() => _confetti.value++;

  void _trackClick(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    if (event.buttons != kSecondaryMouseButton) return;
    _clickAt = event.position;
    _clickedAt = DateTime.now();
  }

  void _showHabitActions(HabitsController controller, Habit habit) {
    final at = DateTime.now().difference(_clickedAt).inMilliseconds < 800
        ? _clickAt
        : null;
    _clickedAt = DateTime(0);
    showHabitActions(
      context,
      controller,
      habit,
      at: at,
      );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final order = context.watch<CategoriesController>().categories;
    final sortCompletedLast = settings.sortCompletedLast;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: stackedRows(context)
            ? null
            : FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(context.l10n.today),
              ),
        actions: const [],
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
              if (controller.isEmpty) return const _EmptyState();

              final start = settings.startDate.atMidnight;
              if (AppClock.today().isBefore(start)) {
                return UpcomingHabitList(
                  habits: controller.habits,
                  start: start,
                  onOpen: _openDetails,
                );
              }

              final all = controller.habits;
              final today = AppClock.now();
              final active = all
                  .where((h) => !h.isPausedOn(today) && h.isScheduledOn(today))
                  .toList();
              final counted = active.where((h) => !h.tracking).toList();
              final due = counted
                  .where((h) => !h.isPeriodCompleteOn(today))
                  .toList();
              final finished = due
                  .where((h) => h.isCompletedOn(today) || h.isCoveredOn(today))
                  .toList();
              final done = finished.length;
              final total = due.length;
              final weight =
                  due.fold<int>(0, (sum, h) => sum + h.difficultyWeight);
              final ratio = weight == 0
                  ? (counted.isEmpty ? 0.0 : 1.0)
                  : finished.fold<int>(0, (sum, h) => sum + h.difficultyWeight) /
                      weight;

              final categories = habitCategories(all, order);
              if (_category != null && !categories.contains(_category)) {
                _category = null;
              }
              final scheduled =
                  all.where((h) => h.isScheduledOn(today)).toList();
              final tracked = settings.hideTracking
                  ? scheduled.where((h) => !h.tracking).toList()
                  : scheduled;
              final listed = settings.hideClean
                  ? tracked
                      .where((h) =>
                          h.kind != HabitKind.negative || h.isRelapseOn(today))
                      .toList()
                  : tracked;
              final inCategory = _category == null
                  ? listed
                  : listed.where((h) => h.category == _category).toList();
              final needle = _search.trim().toLowerCase();
              final filtered = needle.isEmpty
                  ? inCategory
                  : inCategory
                      .where((h) => h.name.toLowerCase().contains(needle))
                      .toList();

              final settling = filtered
                  .where((h) =>
                      !_frozen.containsKey(h.id) &&
                      h.isPeriodCompleteOn(today))
                  .toList();
              final settlingIds = {for (final habit in settling) habit.id};
              final pending = filtered
                  .where((h) => !settlingIds.contains(h.id))
                  .toList();
              final hidingDone = settings.hideDone;
              final shown = hidingDone
                  ? pending
                      .where((h) => !(_frozen[h.id] ?? h.isDoneForNow))
                      .where((h) => !h.isPausedOn(today))
                      .toList()
                  : pending;
              final visible = !sortCompletedLast
                  ? shown
                  : _completedLast(shown);
              _visible = visible;
              final hidden = !todayFiltered(settings)
                  ? const <Habit>[]
                  : _hiddenFrom(
                      scheduled,
                      [...visible, ...settling],
                      settings.hideTracking,
                    );
              if (hidden.isEmpty) _peek = false;
              if (settling.isEmpty) _peekSettled = false;
              final more = _peek ? hidden : const <Habit>[];
              final settlingMore = _peekSettled ? settling : const <Habit>[];
              _peeked = {
                for (final habit in [...more, ...settlingMore]) habit.id,
              };
              final fold = hidden.isEmpty
                  ? null
                  : FoldHeader(
                      label: _foldLabel(hidden, today),
                      expanded: _peek,
                      onTap: () => setState(() => _peek = !_peek),
                    );
              final settledFold = settling.isEmpty
                  ? null
                  : FoldHeader(
                      label: _settledLabel(settling),
                      expanded: _peekSettled,
                      onTap: () =>
                          setState(() => _peekSettled = !_peekSettled),
                    );
              final allDone =
                  hidingDone && visible.isEmpty && filtered.isNotEmpty;
              void openFilter() => _openFilter();

              final header = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const DailyQuote(),
                  const SizedBox(height: 8),
                  if (settings.showTodayProgress)
                    TodayProgress(
                      done: done,
                      total: total,
                      ratio: ratio,
                      hasHabits: counted.isNotEmpty,
                    ),
                  const SizedBox(height: 14),
                  CategoryChipBar(
                    categories: categories,
                    selected: _category,
                    onSelected: _pickCategory,
                    filtered: todayFiltered(settings) || _search.isNotEmpty,
                    onFilter: openFilter,
                  ),
                  const SizedBox(height: 14),
                  if (allDone) const TodayAllDone(),
                ],
              );

              final ValueChanged<Habit>? swipe = settings.swipeCards
                  ? (habit) => _toggle(habit)
                  : null;
              Future<void> refresh() async {
                await Future<void>.delayed(const Duration(milliseconds: 300));
                controller.reload();
              }

              if (scheduled.isEmpty) {
                return RefreshIndicator(
                  color: context.colors.primary,
                  strokeWidth: 2.5,
                  edgeOffset: MediaQuery.paddingOf(context).top,
                  displacement: 40,
                  onRefresh: refresh,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: context.pagePadding(
                          16,
                          8 + MediaQuery.paddingOf(context).top,
                          16,
                          0,
                        ),
                        sliver: SliverToBoxAdapter(child: header),
                      ),
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 104),
                          child: Center(child: _NothingToday()),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                color: context.colors.primary,
                strokeWidth: 2.5,
                edgeOffset: MediaQuery.paddingOf(context).top,
                displacement: 40,
                onRefresh: refresh,
                child: ClassicHabitList(
                  habits: visible,
                  header: header,
                  settledFold: settledFold,
                  settled: settlingMore,
                  fold: fold,
                  more: more,
                  onOpen: _openDetails,
                  onToggleToday: (habit) => _toggle(habit),
                  onLongPress: (habit) =>
                      _showHabitActions(controller, habit),
                  onSwipe: swipe,
                  leaving: _leaving,
                ),
              );
            },
          ),
          ),
          HeaderBlur(scrolled: _scrolled),
          Positioned.fill(
            child: RepaintBoundary(
              child: ValueListenableBuilder<int>(
                valueListenable: _confetti,
                builder: (context, trigger, _) =>
                    CelebrationOverlay(trigger: trigger),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openDetails(Habit habit) {
    AppNavigator.clearPane();
    if (isWideLayout(context)) AppNavigator.paneItem.value = habit.id;
    AppNavigator.push(HabitDetailsPage(habitId: habit.id), fade: true);
  }

  Future<void> _toggle(Habit habit) async {
    final controller = context.read<HabitsController>();
    final date = AppClock.now();
    if (habit.isPeriodCompleteOn(date)) return;
    if (habit.kind == HabitKind.negative && !isRelapse(habit, date)) {
      final spent = await askRelapse(context, habit);
      if (spent == null || !mounted) return;
      await controller.logRelapse(habit.id, date, spent: spent);
      return;
    }
    if (!await confirmUnscheduledDay(context, habit: habit, date: date)) return;

    final id = habit.id;
    final wasSettled = habit.isDoneForNow;
    final wasDone = habit.isCompletedOn(date);
    final animate = !_moving(id);
    animate ? _frozen[id] = wasSettled : _stopMoving(id);

    await controller.toggle(id, date);
    if (!mounted) return;

    final updated = controller.byId(id);
    if (!wasDone &&
        !habit.tracking &&
        (updated?.isCompletedOn(date) ?? false)) {
      _celebrate();
    }
    if (!animate) return;

    final settled = updated?.isDoneForNow ?? wasSettled;
    if (settled == wasSettled || !_changesSlot(id, settled)) {
      setState(() => _frozen.remove(id));
      return;
    }
    _timers[id] = Timer(
      settled ? _sinkDelay : Duration.zero,
      () => _leave(id),
    );
  }

  bool _moving(String id) => _timers.containsKey(id);

  void _stopMoving(String id) {
    _timers.remove(id)?.cancel();
    _leaving.remove(id);
    _frozen.remove(id);
  }

  void _leave(String id) {
    if (!mounted) return;
    setState(() => _leaving.add(id));
    _timers[id] = Timer(slotTransitionDuration, () {
      if (!mounted) return;
      setState(() => _stopMoving(id));
    });
  }

  List<Habit> _completedLast(List<Habit> habits, {String? id, bool? settled}) {
    final pending = <Habit>[];
    final done = <Habit>[];
    for (final habit in habits) {
      final isDone = habit.id == id && settled != null
          ? settled
          : (_frozen[habit.id] ?? habit.isDoneForNow);
      (isDone ? done : pending).add(habit);
    }
    return [...pending, ...done];
  }

  bool _changesSlot(String id, bool settled) {
    if (_peeked.contains(id)) return false;
    final settings = context.read<SettingsController>();
    if (settings.hideDone) return true;
    if (!settings.sortCompletedLast) return false;
    final before = _completedLast(_visible);
    final after = _completedLast(_visible, id: id, settled: settled);
    return before.indexWhere((h) => h.id == id) !=
        after.indexWhere((h) => h.id == id);
  }

  List<Habit> _hiddenFrom(
    List<Habit> all,
    List<Habit> shown,
    bool hideTracking,
  ) {
    final ids = {for (final habit in shown) habit.id};
    return [
      for (final habit in all)
        if (!ids.contains(habit.id) &&
            !(hideTracking && habit.tracking) &&
            (_category == null || habit.category == _category))
          habit,
    ];
  }

  String _foldLabel(List<Habit> hidden, DateTime today) {
    final count = hidden.length;
    if (hidden.every((habit) => habit.isDoneForNow)) {
      return context.l10n.today_fold_done(count);
    }
    return context.l10n.today_fold_hidden(count);
  }

  String _settledLabel(List<Habit> settled) {
    final count = settled.length;
    final monthly =
        settled.every((habit) => habit.interval == HabitInterval.monthly);
    return monthly
        ? context.l10n.today_fold_month_done(count)
        : context.l10n.today_fold_week_done(count);
  }
}

class _NothingToday extends StatelessWidget {
  const _NothingToday();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.calendarCheck, size: 30, color: context.tokens.muted),
          const SizedBox(height: 10),
          Text(
            context.l10n.today_empty,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: context.colors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.today_empty_sub,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: context.tokens.muted),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: LucideIcons.sprout,
      title: context.l10n.empty_title,
      message: context.l10n.empty_body,
      action: FilledButton.icon(
        onPressed: () => AppNavigator.push(
          const HabitFormPage(),
          fullscreenDialog: true,
        ),
        icon: const Icon(LucideIcons.plus, size: 18),
        label: Text(context.l10n.add_habit),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
