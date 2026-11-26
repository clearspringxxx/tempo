import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/app_lock.dart';
import 'package:tempo/app/lock_design.dart';
import 'package:tempo/app/pin_setup_page.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/database/local_store.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/core/widgets/sheet_type.dart';
import 'package:tempo/core/utils/app_dirs.dart';
import 'package:tempo/core/utils/app_snackbar.dart';
import 'package:tempo/core/utils/share_origin.dart';
import 'package:tempo/core/widgets/app_confirm_dialog.dart';
import 'package:tempo/features/habits/state/categories_controller.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/services/notification_service.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/features/settings/widgets/minimal_settings_widgets.dart';
import 'package:tempo/services/backup_service.dart';
import 'package:tempo/services/auto_sync.dart';
import 'package:tempo/services/folder_sync.dart';

class SettingsActions {
  const SettingsActions._();

  static Future<void> exportBackup(BuildContext context) async {
    final controller = context.read<HabitsController>();
    final ok = await controller.exportBackup(origin: shareOrigin(context));
    if (!context.mounted) return;
    ok
        ? AppSnackbar.success(context, context.l10n.backup_saved)
        : AppSnackbar.warning(context, context.l10n.export_cancelled);
  }

  static Future<void> setWeekStart(BuildContext context, int weekday) async {
    final habits = context.read<HabitsController>();
    await context.read<SettingsController>().setWeekStart(weekday);
    habits.recount();
  }

  static Future<void> setSecondChances(BuildContext context, bool value) async {
    final habits = context.read<HabitsController>();
    await context.read<SettingsController>().setSecondChances(value);
    habits.recount();
  }

  /// Moves the day every habit's history begins, dropping the check-ins that
  /// sit before it so plans and statistics agree with the new start.
  static Future<void> setStartDate(BuildContext context, DateTime day) async {
    final settings = context.read<SettingsController>();
    final habits = context.read<HabitsController>();
    final target = day.atMidnight;
    if (target.isAtSameMomentAs(settings.startDate.atMidnight)) return;

    final doomed = habits.habits
        .expand((habit) => habit.completions.keys)
        .where((key) => dayKeyEpoch(key) < target.epochDay)
        .length;

    if (doomed > 0) {
      final ok = await showAppConfirmDialog(
        context,
        title: context.l10n.start_date_wipe_title,
        message: context.l10n.start_date_wipe_body(doomed),
        confirmLabel: context.l10n.start_date_wipe_confirm,
      );
      if (ok != true || !context.mounted) return;
    }

    await settings.setStartDate(target);
    if (doomed > 0) await LocalStore.dropBefore(habits.habits, target);
    await habits.reload();
    await habits.rescheduleAllReminders();
    if (!context.mounted) return;
    doomed > 0
        ? AppSnackbar.success(context, context.l10n.start_date_wiped(doomed))
        : AppSnackbar.success(context, context.l10n.start_date_saved);
  }

  static Future<void> pickStartDate(BuildContext context) async {
    final today = AppClock.today();
    final picked = await showDatePicker(
      context: context,
      initialDate: context.read<SettingsController>().startDate,
      firstDate: DateTime(today.year - 30),
      lastDate: DateTime(today.year + 1, 12, 31),
    );
    if (picked == null || !context.mounted) return;
    await setStartDate(context, picked);
  }

  static Future<void> importBackup(BuildContext context) async {
    final controller = context.read<HabitsController>();
    final replace = await _askImportMode(context);
    if (replace == null || !context.mounted) return;
    final error = await controller.importBackup(replace: replace);
    if (!context.mounted) return;
    if (error == null) {
      await context.read<SettingsController>().reloadFromStore();
      await controller.reload();
      if (!context.mounted) return;
      context.read<CategoriesController>().reload();
      AppSnackbar.success(context, context.l10n.habits_imported);
    } else {
      AppSnackbar.error(context, error);
    }
  }

  static bool canRefresh(BuildContext context) {
    final settings = context.watch<SettingsController>();
    return settings.autoBackup > 0 && settings.autoBackupFolder.isNotEmpty;
  }

  static Future<void> reloadAll(BuildContext context) async {
    final habits = context.read<HabitsController>();
    await habits.reload();
    if (!context.mounted) return;
    context.read<CategoriesController>().reload();
  }

  static Future<void> refreshFolder(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final brought = await LocalStore.guardWrites(FolderSync.pull);
    if (!context.mounted) return;
    if (brought > 0) await reloadAll(context);
    if (!context.mounted) return;
    await settings.runAutoBackup(force: true);
    if (!context.mounted) return;
    brought > 0
        ? AppSnackbar.success(context, context.l10n.refresh_brought)
        : AppSnackbar.info(context, context.l10n.refresh_nothing);
  }

  static String autoBackupLabel(BuildContext context, int value) => switch (value) {
        1 => context.l10n.auto_backup_daily,
        2 => context.l10n.auto_backup_weekly,
        _ => context.l10n.auto_backup_off,
      };

  static String autoBackupSubtitle(BuildContext context) {
    final settings = context.watch<SettingsController>();
    if (settings.autoBackup == 0) return context.l10n.auto_backup_sub;
    final last = settings.autoBackupAt;
    final label = autoBackupLabel(context, settings.autoBackup);
    if (last == null) return label;
    final locale = Localizations.localeOf(context).toString();
    return '$label  ·  ${DateFormat.yMMMd(locale).add_Hm().format(last)}';
  }

  static String backupFolderLabel(BuildContext context, String path) {
    if (path.isEmpty) return context.l10n.auto_backup_folder_default;
    final parts = path.split(RegExp(r'[\\/]')).where((p) => p.isNotEmpty);
    return parts.isEmpty ? path : parts.last;
  }

  static Future<void> chooseBackupFolder(BuildContext context) async {
    final settings = context.read<SettingsController>();
    if (!await BackupService.ensureStorageAccess()) {
      if (context.mounted) {
        AppSnackbar.warning(context, context.l10n.auto_backup_no_permission);
      }
      return;
    }
    final picked = await BackupService.pickBackupFolder();
    if (picked == null) return;
    if (picked.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, context.l10n.auto_backup_folder_failed);
      }
      return;
    }
    await settings.setAutoBackupFolder(picked);
    if (context.mounted) {
      AppSnackbar.success(context, context.l10n.auto_backup_folder_set);
    }
  }

  static Future<void> pickAutoBackup(BuildContext context) async {
    final settings = context.read<SettingsController>();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: Consumer<SettingsController>(
          builder: (sheetContext, s, _) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SheetTitle(
                  context.l10n.auto_backup,
                  subtitle: context.l10n.auto_backup_where,
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < 3; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      autoBackupLabel(context, i),
                      style: sheetOptionStyle(
                        sheetContext,
                        selected: s.autoBackup == i,
                      ),
                    ),
                    trailing: s.autoBackup == i
                        ? Icon(LucideIcons.check, color: context.colors.primary)
                        : null,
                    onTap: () => settings.setAutoBackup(i),
                  ),
                const Divider(height: 20),
                if (!Platform.isIOS)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(LucideIcons.folder, color: context.tokens.muted),
                  title: Text(
                    context.l10n.auto_backup_folder,
                    style: sheetOptionStyle(sheetContext, size: 15),
                  ),
                  subtitle: Text(
                    backupFolderLabel(context, s.autoBackupFolder),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: s.autoBackupFolder.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(LucideIcons.x, size: 18),
                          onPressed: () => settings.setAutoBackupFolder(''),
                        ),
                  onTap: () => chooseBackupFolder(sheetContext),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    LucideIcons.fileText,
                    color: context.tokens.muted,
                  ),
                  title: Text(
                    context.l10n.readable_copy,
                    style: sheetOptionStyle(sheetContext, size: 15),
                  ),
                  subtitle: Text(context.l10n.readable_copy_sub),
                  value: s.readableCopy,
                  onChanged: settings.setReadableCopy,
                ),
                if (s.autoBackupFolder.isNotEmpty)
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    LucideIcons.refreshCw,
                    color: context.tokens.muted,
                  ),
                  title: Text(
                    context.l10n.auto_sync,
                    style: sheetOptionStyle(sheetContext, size: 15),
                  ),
                  subtitle: Text(context.l10n.auto_sync_sub),
                  value: s.autoSync,
                  onChanged: (value) async {
                    await settings.setAutoSync(value);
                    if (value) AutoSync.changed();
                  },
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () async {
                      final ok = await settings.runAutoBackup(force: true);
                      if (!sheetContext.mounted) return;
                      Navigator.of(sheet).pop();
                      ok
                          ? AppSnackbar.success(
                              context, context.l10n.backup_saved)
                          : AppSnackbar.error(
                              context, context.l10n.auto_backup_folder_failed);
                    },
                    icon: const Icon(LucideIcons.play, size: 16),
                    label: Text(context.l10n.auto_backup_run_now),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> clearProgress(BuildContext context) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: context.l10n.clear_progress,
      message: context.l10n.clear_progress_warning,
      confirmLabel: context.l10n.clear_progress_confirm,
      icon: LucideIcons.eraser,
    );
    if (confirmed != true || !context.mounted) return;

    await context.read<HabitsController>().clearProgress();
    if (!context.mounted) return;
    AppSnackbar.success(context, context.l10n.clear_progress_done);
  }

  static Future<void> wipeEverything(BuildContext context) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: context.l10n.wipe_data,
      message: context.l10n.wipe_data_warning,
      confirmLabel: context.l10n.wipe_data_confirm,
      icon: LucideIcons.triangleAlert,
    );
    if (confirmed != true || !context.mounted) return;

    final again = await showAppConfirmDialog(
      context,
      title: context.l10n.wipe_data_sure,
      message: context.l10n.wipe_data_sure_body,
      confirmLabel: context.l10n.wipe_data_confirm,
      icon: LucideIcons.triangleAlert,
    );
    if (again != true || !context.mounted) return;

    await BackupService.safetyCopy();
    await NotificationService().cancelAll();
    await LocalStore.wipeEverything();
    if (!context.mounted) return;
    await context.read<HabitsController>().reload();
    if (!context.mounted) return;
    context.read<CategoriesController>().reload();
    await context.read<SettingsController>().reloadFromStore();
    if (!context.mounted) return;
    AppSnackbar.success(context, context.l10n.wipe_data_done);
    if (isMobile) await openAppSettings();
  }

  static Future<void> toggleAppLock(BuildContext context, bool value) async {
    final settings = context.read<SettingsController>();
    if (!value) {
      if (settings.appLockMode == 1 &&
          settings.hasAppLockPin &&
          !await showPinCheck()) {
        return;
      }
      await AppLockService.setSecure(false);
      await settings.setAppLock(false);
      return;
    }
    if (settings.appLockMode == 1 && settings.hasAppLockPin) {
      await AppLockService.setSecure(true);
      await settings.setAppLock(true);
      return;
    }
    if (!await AppLockService.isAvailable()) {
      if (!await _usePin(settings)) return;
      await AppLockService.setSecure(true);
      await settings.setAppLock(true);
      return;
    }
    if (!context.mounted) return;
    final ok = await AppLockService.authenticate(context.l10n.app_lock_sub);
    if (!context.mounted) return;
    if (!ok) {
      AppSnackbar.error(context, context.l10n.app_lock_failed);
      return;
    }
    await settings.setAppLockMode(0);
    await AppLockService.setSecure(true);
    await settings.setAppLock(true);
  }

  static Future<bool> _usePin(SettingsController settings) async {
    if (!settings.hasAppLockPin && !await showPinSetup()) return false;
    await settings.setAppLockMode(1);
    return true;
  }

  static Future<void> chooseLockMethod(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final reason = context.l10n.app_lock_sub;
    await showLockMethodSheet(
      context,
      index: settings.appLockMode,
      onSelected: (i) async {
        if (i == settings.appLockMode) return;
        if (i == 1) {
          await _usePin(settings);
          return;
        }
        if (settings.hasAppLockPin && !await showPinCheck()) return;
        if (!await AppLockService.isAvailable()) {
          if (context.mounted) {
            AppSnackbar.warning(context, context.l10n.app_lock_unavailable);
          }
          return;
        }
        if (!await AppLockService.authenticate(reason)) return;
        await settings.setAppLockMode(0);
      },
    );
  }

  static Future<void> changePin() async {
    if (!await showPinCheck()) return;
    await showPinSetup();
  }

  static Future<void> toggleQuietWhenDone(
    BuildContext context,
    bool value,
  ) async {
    final habits = context.read<HabitsController>();
    await context.read<SettingsController>().setQuietWhenDone(value);
    habits.refreshDoneReminders();
  }

  static Future<bool?> _askImportMode(BuildContext context) {
    return showDialog<bool?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.import_backup),
        content: Text(context.l10n.import_question_body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.import_merge),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              context.l10n.import_replace,
              style: TextStyle(color: context.tokens.danger),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> pickProfilePhoto(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 85,
    );
    if (picked == null) return;
    final dir = await appDataDir();
    final dest =
        '${dir.path}/profile_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(picked.path).copy(dest);
    final old = settings.profilePhoto;
    await settings.setProfilePhoto(dest);
    if (old.isNotEmpty && old != dest) {
      try {
        await File(old.split('?').first).delete();
      } catch (_) {}
    }
  }

  static Future<void> pickBackgroundImage(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 90,
    );
    if (picked == null) return;
    final dir = await appDataDir();
    final dest = '${dir.path}/bg_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(picked.path).copy(dest);
    final old = settings.bgImage;
    await settings.setBackgroundImage(dest);
    await settings.setAppBackground(4);
    if (old.isNotEmpty && old != dest) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
  }

  static Future<void> editProfile(BuildContext context) {
    return showOptionSheet(
      context,
      title: context.l10n.edit_profile,
      options: [context.l10n.change_photo, context.l10n.edit_name],
      icons: const [LucideIcons.image, LucideIcons.userPen],
      index: -1,
      onSelected: (i) => i == 0 ? pickProfilePhoto(context) : editName(context),
    );
  }

  static Future<void> editName(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: settings.profileName),
    );
    if (name != null) await settings.setProfileName(name);
  }

  static const appLockDelays = [0, 30, 60, 300];

  static int appLockDelayIndex(int seconds) {
    final index = appLockDelays.indexOf(seconds);
    return index < 0 ? 0 : index;
  }

  static List<String> appLockDelayLabels(BuildContext context) => [
        context.l10n.app_lock_delay_instant,
        context.l10n.app_lock_delay_seconds('30'),
        context.l10n.minutes_short('1'),
        context.l10n.minutes_short('5'),
      ];

  static List<String> celebrationLabels(BuildContext context) => [
        context.l10n.celebration_confetti,
        context.l10n.celebration_fireworks,
        context.l10n.celebration_surprise,
        context.l10n.celebration_none,
      ];

  static List<String> dayStartLabels(BuildContext context) => [
        context.l10n.day_start_midnight,
        for (var h = 1; h <= 6; h++) context.l10n.day_start_hour('$h'),
      ];

  static String backgroundLabel(BuildContext context, int index) =>
      switch (index) {
        1 => context.l10n.bg_gradient,
        2 => context.l10n.bg_dots,
        3 => context.l10n.bg_oled,
        4 => context.l10n.custom,
        _ => context.l10n.bg_solid,
      };

  static String languageLabel(BuildContext context, String code) =>
      code.isEmpty ? context.l10n.system : languageName(localeFromCode(code));

  static String languageName(Locale locale) {
    const names = <String, String>{
      'en': 'English',
      'zh': '简体中文',
    };
    return names[locale.languageCode] ?? locale.languageCode.toUpperCase();
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.edit_name),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(hintText: context.l10n.your_name),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(context.l10n.save),
        ),
      ],
    );
  }
}
