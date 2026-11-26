import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/core/routing/app_navigator.dart';
import 'package:tempo/core/utils/app_snackbar.dart';
import 'package:tempo/core/utils/share_origin.dart';
import 'package:tempo/core/widgets/app_confirm_dialog.dart';
import 'package:tempo/core/widgets/pointer_menu.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/pages/habit_details_page.dart';
import 'package:tempo/features/habits/pages/habit_form_page.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/habit_links_sheet.dart';
import 'package:tempo/features/habits/widgets/rest_days_sheet.dart';

/// Bottom sheet (or right click menu) with everything you can do to a habit.
void showHabitActions(
  BuildContext context,
  HabitsController controller,
  Habit habit, {
  Offset? at,
}) {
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
          LucideIcons.armchair,
          context.l10n.rest_days,
          () => run(() => showRestDaysSheet(context, habit: habit)),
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
          () => run(() => exportHabit(context, controller, habit)),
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
          () => run(() => confirmArchive(context, controller, habit)),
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

Future<void> exportHabit(
  BuildContext context,
  HabitsController controller,
  Habit habit,
) async {
  final ok = await controller.exportBackup(
    origin: shareOrigin(context),
    only: habit,
  );
  if (!context.mounted) return;
  ok
      ? AppSnackbar.success(context, context.l10n.backup_saved)
      : AppSnackbar.warning(context, context.l10n.export_cancelled);
}

Future<void> confirmArchive(
  BuildContext context,
  HabitsController controller,
  Habit habit,
) async {
  final confirmed = await showAppConfirmDialog(
    context,
    title: context.l10n.archive_habit,
    message: context.l10n.archive_habit_body(habit.name),
    confirmLabel: context.l10n.archive,
    icon: LucideIcons.archive,
  );
  if (confirmed != true || !context.mounted) return;
  await controller.archive(habit.id);
  if (!context.mounted) return;
  AppSnackbar.action(
    context,
    context.l10n.habit_archived,
    label: context.l10n.undo,
    onPressed: () => controller.restore(habit.id),
  );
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
