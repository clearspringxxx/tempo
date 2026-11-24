import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:tempo/core/shortcuts/app_shortcuts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/core/widgets/fold_header.dart';
import 'package:tempo/core/widgets/pointer_menu.dart';
import 'package:tempo/core/routing/app_navigator.dart';
import 'package:tempo/core/routing/back_handlers.dart';
import 'package:tempo/core/utils/app_snackbar.dart';
import 'package:tempo/core/utils/responsive.dart';
import 'package:tempo/core/utils/share_origin.dart';
import 'package:tempo/core/widgets/app_confirm_dialog.dart';
import 'package:tempo/core/widgets/app_empty_state.dart';
import 'package:tempo/core/widgets/celebration_overlay.dart';
import 'package:tempo/features/habits/data/category.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/habit_details_page.dart';
import 'package:tempo/features/habits/pages/habit_form_page.dart';
import 'package:tempo/features/habits/state/categories_controller.dart';
import 'package:tempo/features/habits/widgets/category_editor_sheet.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/classic_habit_list.dart';
import 'package:tempo/features/habits/widgets/daily_quote.dart';
import 'package:tempo/features/habits/widgets/today_filter_sheet.dart';
import 'package:tempo/features/habits/widgets/relapse_dialog.dart';
import 'package:tempo/features/habits/widgets/slot_transition.dart';
import 'package:tempo/features/habits/widgets/today_progress.dart';
import 'package:tempo/features/habits/widgets/unscheduled_day_dialog.dart';
import 'package:tempo/features/habits/widgets/vacation_sheet.dart';
import 'package:tempo/features/habits/widgets/habit_links_sheet.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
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
  bool _reordering = false;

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
    BackHandlers.add(_backOut);
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_trackClick);
    BackHandlers.remove(_backOut);
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _confetti.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  bool _backOut() {
    if (!_reordering || !BackHandlers.isVisible(context)) return false;
    setState(() => _reordering = false);
    return true;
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
    Future<void> show(WidgetBuilder builder) => at == null
        ? showModalBottomSheet<void>(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            builder: builder,
          )
        : showPointerMenu(context, at: at, builder: builder);
    show(
      (sheetContext) {
        void run(VoidCallback action) {
          Navigator.of(sheetContext).pop();
          action();
        }

        final actions = <(IconData, String, VoidCallback, bool)>[
          (
            LucideIcons.pencil,
            context.l10n.edit_habit,
            () => run(() => AppNavigator.push(
                  HabitFormPage(habit: habit),
                  fullscreenDialog: true,
                )),
            false,
          ),
          (
            LucideIcons.chartColumn,
            context.l10n.statistics,
            () => run(() => AppNavigator.push(
                  HabitDetailsPage(habitId: habit.id),
                  fullscreenDialog: true,
                )),
            false,
          ),
          (
            LucideIcons.palmtree,
            context.l10n.vacation_mode,
            () => run(() => showVacationSheet(context, habit: habit)),
            false,
          ),
          (
            LucideIcons.arrowUpDown,
            context.l10n.reorder,
            () => run(() {
                  _pickCategory(null);
                  setState(() => _reordering = true);
                }),
            false,
          ),
          (
            LucideIcons.copy,
            context.l10n.duplicate_habit,
            () => run(() => AppNavigator.push(
                  HabitFormPage(template: habit),
                  fullscreenDialog: true,
                )),
            false,
          ),
          (
            LucideIcons.fileDown,
            context.l10n.export_habit,
            () => run(() => _exportHabit(controller, habit)),
            false,
          ),
          if (Platform.isAndroid)
            (
              LucideIcons.link,
              context.l10n.habit_links,
              () => run(() => showHabitLinksSheet(context, habit: habit)),
              false,
            ),
          (
            LucideIcons.archive,
            context.l10n.archive_habit,
            () => run(() => _confirmDelete(controller, habit)),
            true,
          ),
        ];

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (icon, label, onTap, danger) in actions)
                  _ActionTile(
                    icon: icon,
                    label: label,
                    danger: danger,
                    onTap: onTap,
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _exportHabit(HabitsController controller, Habit habit) async {
    final ok = await controller.exportBackup(
      origin: shareOrigin(context),
      only: habit,
    );
    if (!mounted) return;
    ok
        ? AppSnackbar.success(context, context.l10n.backup_saved)
        : AppSnackbar.warning(context, context.l10n.export_cancelled);
  }

  Future<void> _confirmDelete(HabitsController controller, Habit habit) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: context.l10n.archive_habit,
      message: context.l10n.archive_habit_body(habit.name),
      confirmLabel: context.l10n.archive,
      icon: LucideIcons.archive,
    );
    if (confirmed == true) {
      await controller.archive(habit.id);
      if (!mounted) return;
      AppSnackbar.action(
        context,
        context.l10n.habit_archived,
        label: context.l10n.undo,
        onPressed: () => controller.restore(habit.id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final order = context.watch<CategoriesController>().categories;
    final sortCompletedLast = settings.sortCompletedLast;
    final bigText = MediaQuery.textScalerOf(context).scale(14) > 20;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: _reordering
            ? Text(context.l10n.reorder)
            : stackedRows(context)
                ? null
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(context.l10n.today),
                  ),
        actions: !_reordering
            ? [
                GlassIconButton(
                  icon: settings.compactCards
                      ? LucideIcons.chevronsUpDown
                      : LucideIcons.chevronsDownUp,
                  tooltip: settings.compactCards
                      ? context.l10n.expand_cards
                      : context.l10n.collapse_cards,
                  onTap: () => settings.setCompactCards(!settings.compactCards),
                ),
                const SizedBox(width: 8),
                if (bigText)
                  GlassIconButton(
                    icon: LucideIcons.plus,
                    tooltip: context.l10n.add_habit,
                    onTap: () => AppNavigator.push(
                      const HabitFormPage(),
                      fullscreenDialog: true,
                    ),
                  )
                else
                  GlassPill(
                    tint: context.colors.primary,
                    onTap: () => AppNavigator.push(
                      const HabitFormPage(),
                      fullscreenDialog: true,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.plus,
                          size: 16,
                          color: context.colors.onPrimary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          context.l10n.new_label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: context.colors.onPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(width: 16),
              ]
            : const [],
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

              final categories = _categoriesOf(all, order);
              if (_category != null && !categories.contains(_category)) {
                _category = null;
              }
              final scheduled = settings.todayOnly
                  ? all.where((h) => h.isScheduledOn(today)).toList()
                  : all;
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

              final settling = _reordering
                  ? const <Habit>[]
                  : filtered
                      .where((h) =>
                          !_frozen.containsKey(h.id) &&
                          h.isPeriodCompleteOn(today))
                      .toList();
              final settlingIds = {for (final habit in settling) habit.id};
              final pending = _reordering
                  ? filtered
                  : filtered
                      .where((h) => !settlingIds.contains(h.id))
                      .toList();
              final hidingDone = settings.hideDone && !_reordering;
              final shown = hidingDone
                  ? pending
                      .where((h) => !(_frozen[h.id] ?? h.isDoneForNow))
                      .where((h) => !h.isPausedOn(today))
                      .toList()
                  : pending;
              final visible = _reordering || !sortCompletedLast
                  ? shown
                  : _completedLast(shown);
              _visible = visible;
              final hidden = _reordering || !todayFiltered(settings)
                  ? const <Habit>[]
                  : _hiddenFrom(
                      all,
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

              final header = _reordering
                  ? _ReorderBanner(text: context.l10n.reorder_hint)
                  : Column(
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
                        _CategoryBar(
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
              return RefreshIndicator(
                color: context.colors.primary,
                strokeWidth: 2.5,
                edgeOffset: MediaQuery.paddingOf(context).top,
                displacement: 40,
                onRefresh: () async {
                  await Future<void>.delayed(
                      const Duration(milliseconds: 300));
                  controller.reload();
                },
                child: ClassicHabitList(
                  habits: visible,
                  reordering: _reordering,
                  header: header,
                  settledFold: settledFold,
                  settled: settlingMore,
                  fold: fold,
                  more: more,
                  onReorder: (oldIndex, newIndex) =>
                      controller.reorder(visible, oldIndex, newIndex),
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
    if (hidden.every((habit) => !habit.isScheduledOn(today))) {
      return context.l10n.today_fold_other(count);
    }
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

  List<String> _categoriesOf(List<Habit> habits, List<Category> order) {
    final set = <String>{};
    for (final h in habits) {
      if (h.category.isNotEmpty) set.add(h.category);
    }
    final ranked = [for (final category in order) category.name];
    return [
      ...ranked.where(set.contains),
      ...set.where((name) => !ranked.contains(name)).toList()..sort(),
    ];
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? context.tokens.danger : context.colors.onSurface;
    return ListTile(
      leading: Icon(icon, color: color, size: 22),
      title: Text(
        label,
        style: TextStyle(fontSize: 16, color: color),
      ),
      onTap: onTap,
    );
  }
}

class _ReorderBanner extends StatelessWidget {
  const _ReorderBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.arrowUpDown, size: 18, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.categories,
    required this.selected,
    required this.onSelected,
    required this.filtered,
    required this.onFilter,
  });

  final List<String> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final bool filtered;
  final VoidCallback? onFilter;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final filter = onFilter;
    return Row(
      children: [
        Expanded(child: SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          if (categories.isNotEmpty)
          _Chip(
            label: context.l10n.all,
            active: selected == null,
            onTap: () => onSelected(null),
            onLongPress: () => showCategoryOrderSheet(context),
          ),
          for (final category in categories)
            _Chip(
              label: context.categoryLabel(category),
              active: selected == category,
              onTap: () => onSelected(category),
              onLongPress: () => showCategoryOrderSheet(context),
            ),
        ],
      ),
        )),
        if (filter != null) ...[
        const SizedBox(width: 8),
        Semantics(
          button: true,
          selected: filtered,
          label: context.l10n.today_filter,
          child: GestureDetector(
            onTap: filter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: filtered ? scheme.primary : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                LucideIcons.listFilter,
                size: 16,
                color: filtered ? scheme.onPrimary : context.tokens.muted,
              ),
            ),
          ),
        ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: AnimatedScale(
            scale: active ? 1 : 0.95,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    active ? scheme.primary : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: DefaultTextStyle.of(context).style.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: active ? scheme.onPrimary : context.tokens.muted,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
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
