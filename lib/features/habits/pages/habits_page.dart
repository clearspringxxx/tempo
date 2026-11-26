import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/extensions/inset_extensions.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/core/routing/app_navigator.dart';
import 'package:tempo/core/utils/responsive.dart';
import 'package:tempo/core/widgets/app_empty_state.dart';
import 'package:tempo/core/widgets/glass.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/habit_details_page.dart';
import 'package:tempo/features/habits/pages/habit_form_page.dart';
import 'package:tempo/features/habits/state/categories_controller.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/category_chip_bar.dart';
import 'package:tempo/features/habits/widgets/habit_actions.dart';
import 'package:tempo/features/habits/widgets/habit_list_tile.dart';
import 'package:tempo/features/habits/widgets/upcoming_habits.dart';
import 'package:tempo/features/settings/settings_actions.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';

/// Every habit in one place: browse, filter, reorder and manage them.
class HabitsPage extends StatefulWidget {
  const HabitsPage({super.key});

  @override
  State<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends State<HabitsPage> {
  String? _category;

  void _add() => AppNavigator.push(
        const HabitFormPage(),
        fullscreenDialog: true,
      );

  void _open(Habit habit) {
    AppNavigator.clearPane();
    if (isWideLayout(context)) AppNavigator.paneItem.value = habit.id;
    AppNavigator.push(HabitDetailsPage(habitId: habit.id), fade: true);
  }

  void _actions(Habit habit) {
    showHabitActions(
      context,
      context.read<HabitsController>(),
      habit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HabitsController>();
    final order = context.watch<CategoriesController>().categories;
    final settings = context.watch<SettingsController>();
    final all = controller.habits;
    final categories = habitCategories(all, order);
    if (_category != null && !categories.contains(_category)) _category = null;
    final listed = _category == null
        ? all
        : all.where((habit) => habit.category == _category).toList();
    final groups = <(String?, List<Habit>)>[
      for (final category in categories)
        if (listed.any((habit) => habit.category == category))
          (category, [
            for (final habit in listed)
              if (habit.category == category) habit,
          ]),
      if (listed.any((habit) => habit.category.isEmpty))
        (null, [
          for (final habit in listed)
            if (habit.category.isEmpty) habit,
        ]),
    ];
    final bigText = MediaQuery.textScalerOf(context).scale(14) > 20;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.habits_tab),
        actions: [
          if (bigText)
            GlassIconButton(
              icon: LucideIcons.plus,
              tooltip: context.l10n.add_habit,
              onTap: _add,
            )
          else
            GlassPill(
              tint: context.colors.primary,
              onTap: _add,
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
        ],
      ),
      body: controller.isEmpty
          ? AppEmptyState(
              icon: LucideIcons.sprout,
              title: context.l10n.habits_empty,
              message: context.l10n.habits_empty_sub,
              action: FilledButton.icon(
                onPressed: _add,
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text(context.l10n.add_habit),
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StartDateCard(
                  start: settings.startDate,
                  onTap: () => SettingsActions.pickStartDate(context),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: CategoryChipBar(
                    categories: categories,
                    selected: _category,
                    onSelected: (category) =>
                        setState(() => _category = category),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.builder(
                          padding: context.pagePadding(16, 4, 16, 140),
                          itemCount: groups.length,
                          itemBuilder: (context, index) {
                            final (category, habits) = groups[index];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    4,
                                    index == 0 ? 0 : 14,
                                    4,
                                    8,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          category == null
                                              ? context.l10n.uncategorized
                                              : context.categoryLabel(category),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: context.tokens.muted,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${habits.length}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: context.tokens.muted
                                              .withValues(alpha: 0.7),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                for (final habit in habits)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: HabitListTile(
                                      habit: habit,
                                      onTap: () => _open(habit),
                                      onLongPress: () => _actions(habit),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
