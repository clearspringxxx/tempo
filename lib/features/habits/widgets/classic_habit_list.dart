import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/widgets/keep_built.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/extensions/inset_extensions.dart';
import 'package:tempo/core/widgets/pane_mark.dart';
import 'package:tempo/core/widgets/stacked_corners.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/widgets/habit_card.dart';
import 'package:tempo/features/habits/widgets/habit_entrance.dart';
import 'package:tempo/features/habits/widgets/slot_transition.dart';
import 'package:tempo/features/habits/widgets/swipe_check.dart';
import 'package:tempo/core/extensions/color_extensions.dart';

class ClassicHabitList extends StatelessWidget {
  const ClassicHabitList({
    super.key,
    required this.habits,
    required this.reordering,
    required this.header,
    required this.onReorder,
    required this.onOpen,
    required this.onToggleToday,
    required this.onLongPress,
    this.onSwipe,
    this.leaving = const {},
    this.settledFold,
    this.settled = const [],
    this.fold,
    this.more = const [],
  });

  final List<Habit> habits;
  final bool reordering;
  final Set<String> leaving;
  final Widget header;
  final Widget? settledFold;
  final List<Habit> settled;
  final Widget? fold;
  final List<Habit> more;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ValueChanged<Habit> onOpen;
  final ValueChanged<Habit> onToggleToday;
  final ValueChanged<Habit> onLongPress;
  final ValueChanged<Habit>? onSwipe;

  @override
  Widget build(BuildContext context) {
    Widget entry(
      BuildContext context,
      Habit habit, {
      required int index,
      required int slot,
      required int groupLength,
      required bool extra,
      required bool allowSwipe,
    }) {
      if (reordering) {
        return ReorderableDelayedDragStartListener(
          key: ValueKey(habit.id),
          index: index,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(
                  child: HabitCard(
                    habit: habit,
                    onOpen: () {},
                    onToggleToday: () {},
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(
                    LucideIcons.gripVertical,
                    color: context.tokens.muted,
                  ),
                ),
              ],
            ),
          ),
        );
      }
      final compact = context.watch<SettingsController>().compactCards;
      final today = AppClock.today();
      final locked = habit.isPeriodCompleteOn(today);
      return HabitEntrance(
        key: ValueKey(habit.id),
        index: index,
        child: Opacity(
          opacity: extra ? 0.6 : 1,
          child: SlotTransition(
            leaving: leaving.contains(habit.id),
            child: Padding(
              padding: EdgeInsets.only(bottom: compact ? 3 : 12),
              child: PaneMark(
                id: habit.id,
                tint: habit.color.shownIn(context),
                corners: compact
                    ? stackedCorners(slot, groupLength)
                    : BorderRadius.circular(24),
                child: SwipeCheck(
                  done: habit.isCompletedOn(today),
                  tint: habit.color.shownIn(context),
                  corners: compact
                      ? stackedCorners(slot, groupLength)
                      : BorderRadius.circular(24),
                  onSwipe: onSwipe == null || !allowSwipe || locked
                      ? null
                      : () => onSwipe!(habit),
                  child: KeepBuilt(
                    keys: [habit, compact, slot, groupLength, today],
                    build: () => HabitCard(
                      habit: habit,
                      corners: compact
                          ? stackedCorners(slot, groupLength)
                          : null,
                      onOpen: () => onOpen(habit),
                      onToggleToday: () => onToggleToday(habit),
                      onLongPress: () => onLongPress(habit),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ReorderableListView.builder(
      padding: context.pagePadding(
        16,
        8 + MediaQuery.paddingOf(context).top,
        16,
        104,
      ),
      itemCount: habits.length +
          (settledFold == null ? 0 : 1 + settled.length) +
          (fold == null ? 0 : 1 + more.length),
      buildDefaultDragHandles: false,
      onReorder: (oldIndex, newIndex) {
        onReorder(oldIndex, newIndex);
      },
      proxyDecorator: (child, index, animation) => Material(
        color: Colors.transparent,
        child: child,
      ),
      header: header,
      itemBuilder: (context, index) {
        if (index < habits.length) {
          return entry(
            context,
            habits[index],
            index: index,
            slot: index,
            groupLength: habits.length,
            extra: false,
            allowSwipe: true,
          );
        }
        var tail = index - habits.length;
        if (settledFold != null) {
          if (tail == 0) {
            return KeyedSubtree(
              key: const ValueKey('settled-fold'),
              child: settledFold!,
            );
          }
          if (tail <= settled.length) {
            final slot = tail - 1;
            return entry(
              context,
              settled[slot],
              index: index,
              slot: slot,
              groupLength: settled.length,
              extra: false,
              allowSwipe: false,
            );
          }
          tail -= 1 + settled.length;
        }
        if (tail == 0) {
          return KeyedSubtree(key: const ValueKey('fold'), child: fold!);
        }
        final slot = tail - 1;
        return entry(
          context,
          more[slot],
          index: index,
          slot: slot,
          groupLength: more.length,
          extra: true,
          allowSwipe: true,
        );
      },
    );
  }
}
