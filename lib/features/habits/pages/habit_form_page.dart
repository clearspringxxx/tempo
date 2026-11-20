import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:tempo/core/shortcuts/app_shortcuts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:tempo/app/theme/app_palette.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/extensions/color_extensions.dart';
import 'package:tempo/core/extensions/inset_extensions.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/core/icons/habit_icons.dart';
import 'package:tempo/core/routing/app_navigator.dart';
import 'package:tempo/core/utils/amount_format.dart';
import 'package:tempo/core/utils/app_snackbar.dart';
import 'package:tempo/core/utils/cover_storage.dart';
import 'package:tempo/core/widgets/top_fade.dart';
import 'package:tempo/core/widgets/app_confirm_dialog.dart';
import 'package:tempo/core/widgets/app_text_field.dart';
import 'package:tempo/core/widgets/section_label.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/data/reminder.dart';
import 'package:tempo/features/habits/data/substep.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/features/habits/widgets/color_picker.dart';
import 'package:tempo/features/habits/widgets/habit_form_basics.dart';
import 'package:tempo/features/habits/widgets/flag_group.dart';
import 'package:tempo/features/habits/widgets/habit_form_kind.dart';
import 'package:tempo/features/habits/widgets/habit_form_schedule.dart';
import 'package:tempo/features/habits/widgets/habit_time_fields.dart';
import 'package:tempo/features/habits/widgets/avoid_stats.dart';
import 'package:tempo/features/habits/widgets/reminder_editor_sheet.dart';
import 'package:tempo/features/habits/widgets/reminder_sound_picker.dart';
import 'package:tempo/features/habits/widgets/reminder_tile.dart';
import 'package:tempo/features/settings/state/settings_controller.dart';
import 'package:tempo/services/notification_service.dart';
import 'package:tempo/services/reminder_sounds.dart';

class HabitFormPage extends StatefulWidget {
  const HabitFormPage({super.key, this.habit, this.template});

  final Habit? habit;
  final Habit? template;

  bool get isEditing => habit != null;

  @override
  State<HabitFormPage> createState() => _HabitFormPageState();
}

class _HabitFormPageState extends State<HabitFormPage> with ShortcutHost {
  @override
  Map<AppShortcut, VoidCallback> get shortcuts => {
        AppShortcut.save: _save,
        AppShortcut.create: () {},
        AppShortcut.createFolder: () {},
        AppShortcut.find: () {},
      };

  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _unitLabel;
  late final TextEditingController _dailyCost;
  final _scroll = ScrollController();
  final _nameFocus = FocusNode();
  final _unitFocus = FocusNode();
  final _noDaysKey = GlobalKey();

  String _icon = HabitIcons.defaultIcon;
  String _category = '';
  Color _color = AppPalette.brand;
  HabitInterval _interval = HabitInterval.daily;
  int _frequency = 1;
  List<int> _scheduleWeekdays = const [1, 3, 5];
  List<int> _weeklyDays = const [];
  int _scheduleEvery = 2;
  DateTime? _scheduleStart;
  DateTime? _avoidSince;
  bool _fromLastDone = false;
  bool _monthWeekday = false;
  ScheduleUnit _scheduleUnit = ScheduleUnit.days;
  String _cover = '';
  int _coverClarity = 100;
  late List<Reminder> _reminders;
  ReminderSound _sound = defaultReminderSound;

  HabitKind _kind = HabitKind.positive;
  QuantKind _quantKind = QuantKind.generic;
  double _quantTarget = 8;
  bool _noGoal = false;
  double _quantIncrement = 1;
  String _bookCover = '';
  double _bookPages = 0;
  bool _tracking = false;
  bool _anyAmount = false;
  bool _atMost = false;
  bool _keepReminding = false;
  bool _trackSpent = false;
  int _cleanGoal = 0;
  double _totalGoal = 0;
  bool _anySteps = false;
  int _stepsNeeded = 1;
  int _difficulty = 0;
  int _startMinute = -1;
  int _durationMinutes = 0;
  List<(int, int)> _moreTimes = const [];
  late List<Substep> _substeps;
  late final String _opened;

  bool get _kindLocked => widget.isEditing;

  DateTime get _startShown =>
      (_scheduleStart ?? widget.habit?.createdAt ?? AppClock.today()).atMidnight;

  bool get _copying => widget.template != null;

  bool get _monthly =>
      _scheduleUnit == ScheduleUnit.months && !_fromLastDone;

  bool get _offersTracking =>
      _tracking || context.watch<SettingsController>().trackingOption;

  bool get _offersDifficulty =>
      _difficulty > 0 || context.watch<SettingsController>().difficultyOption;

  bool get _needsUnit =>
      _kind == HabitKind.quantitative &&
      _quantKind != QuantKind.time &&
      _unitLabel.text.trim().isEmpty;

  Future<void> _reveal(FocusNode node) async {
    if (node.context == null && _scroll.hasClients) {
      await _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
    node.requestFocus();
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      _reveal(_nameFocus);
    } else if (_needsUnit) {
      _reveal(_unitFocus);
    } else if (_noDays) {
      final hint = _noDaysKey.currentContext;
      if (hint != null) {
        Scrollable.ensureVisible(
          hint,
          alignment: 0.5,
          duration: const Duration(milliseconds: 300),
        );
      }
    } else {
      _submit();
    }
  }

  bool get _noDays =>
      _kind != HabitKind.negative &&
      _interval == HabitInterval.weekdays &&
      _scheduleWeekdays.isEmpty;

  @override
  void initState() {
    super.initState();
    final habit = widget.habit ?? widget.template;
    if (habit == null) _color = context.read<SettingsController>().accentColor;
    _name = TextEditingController(text: habit?.name ?? '');
    _name.selection = TextSelection.collapsed(offset: _name.text.length);
    _description = TextEditingController(text: habit?.description ?? '');
    _unitLabel = TextEditingController(text: habit?.unitLabel ?? '');
    _dailyCost = TextEditingController(
      text: (habit?.dailyCost ?? 0) > 0 ? formatAmount(habit!.dailyCost) : '',
    );
    if (habit != null) {
      _icon = habit.icon;
      _category = habit.category;
      _color = habit.color;
      _interval = habit.interval;
      _frequency = habit.targetFrequency;
      if (habit.scheduleWeekdays.isNotEmpty) {
        _scheduleWeekdays = List.of(habit.scheduleWeekdays);
      }
      if (habit.weeklyDays.isNotEmpty) {
        _weeklyDays = List.of(habit.weeklyDays);
      }
      _scheduleEvery = habit.scheduleEvery;
      _scheduleStart = habit.scheduleStart;
      if (widget.isEditing && habit.kind == HabitKind.negative) {
        _avoidSince = habit.createdAt.atMidnight;
      }
      _fromLastDone = habit.fromLastDone;
      _monthWeekday = habit.monthWeekday;
      if (_copying && habit.interval == HabitInterval.everyXDays) {
        _scheduleStart ??= habit.createdAt.atMidnight;
      }
      _scheduleUnit = habit.scheduleUnit;
      _cover = habit.coverPath;
      _coverClarity = habit.coverClarity;
      _reminders = List.of(habit.reminders);
      _sound = ReminderSound(habit.soundName, habit.soundUri);
      _kind = habit.kind;
      _quantKind = habit.quantKind;
      _noGoal = habit.kind == HabitKind.quantitative && habit.perDayTarget <= 0;
      _quantTarget = habit.kind == HabitKind.quantitative && !_noGoal ? habit.perDayTarget : 8;
      _quantIncrement = habit.incrementAmount;
      _bookCover = habit.bookCoverPath;
      _bookPages = habit.bookPages;
      _tracking = habit.tracking;
      _anyAmount = habit.anyAmount;
      _atMost = habit.atMost;
      _keepReminding = habit.keepReminding;
      _trackSpent = habit.trackSpent;
      _cleanGoal = habit.cleanGoal;
      _totalGoal = habit.totalGoal;
      _anySteps = habit.anySteps;
      _stepsNeeded = habit.stepsNeeded;
      _difficulty = habit.difficulty;
      _startMinute = habit.startMinute;
      _durationMinutes = habit.durationMinutes;
      _moreTimes = habit.moreTimes;
      _substeps = List.of(habit.substeps);
    } else {
      _reminders = [];
      _substeps = [];
    }
    _opened = _snapshot();
  }

  String _snapshot() => jsonEncode([
        _name.text,
        _description.text,
        _unitLabel.text,
        _dailyCost.text,
        _icon,
        _category,
        _color.toARGB32(),
        _interval.name,
        _frequency,
        _scheduleWeekdays,
        _weeklyDays,
        _scheduleEvery,
        _scheduleStart?.toIso8601String(),
        _avoidSince?.toIso8601String(),
        _fromLastDone,
        _monthWeekday,
        _scheduleUnit.name,
        _cover,
        _coverClarity,
        [for (final reminder in _reminders) reminder.toMap()],
        _sound.uri,
        _kind.name,
        _quantKind.name,
        _quantTarget,
        _noGoal,
        _quantIncrement,
        _bookCover,
        _bookPages,
        _tracking,
        _anyAmount,
        _atMost,
        _keepReminding,
        _trackSpent,
        _cleanGoal,
        _totalGoal,
        _anySteps,
        _stepsNeeded,
        _difficulty,
        _startMinute,
        _durationMinutes,
        [for (final (start, minutes) in _moreTimes) '$start-$minutes'],
        [for (final step in _substeps) step.toMap()],
      ]);

  Future<void> _close() async {
    if (_snapshot() != _opened) {
      final discard = await showAppConfirmDialog(
        context,
        title: context.l10n.discard_changes,
        message: context.l10n.discard_changes_body,
        confirmLabel: context.l10n.discard,
        cancelLabel: context.l10n.keep_editing,
        icon: LucideIcons.undo2,
      );
      if (discard != true || !mounted) return;
    }
    AppNavigator.pop();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _unitLabel.dispose();
    _dailyCost.dispose();
    _scroll.dispose();
    _nameFocus.dispose();
    _unitFocus.dispose();
    super.dispose();
  }

  void _pickUnit(ScheduleUnit unit) {
    setState(() {
      _scheduleUnit = unit;
      _scheduleEvery = _scheduleEvery.clamp(
        scheduleEveryMin(unit),
        scheduleEveryMax(unit),
      );
    });
  }

  static int _weeklyCap(List<int> days) =>
      days.isEmpty ? 6 : (days.length < 6 ? days.length : 6);

  void _pickWeeklyDays(List<int> days) {
    setState(() {
      _weeklyDays = days;
      if (days.isNotEmpty) {
        final cap = _weeklyCap(days);
        if (_frequency > cap) _frequency = cap;
      }
    });
  }


  bool get _remindersFollowHabit =>
      _kind != HabitKind.negative && _interval == HabitInterval.everyXDays;

  void _applyQuantPreset(QuantKind preset) {
    setState(() {
      _quantKind = preset;
      switch (preset) {
        case QuantKind.water:
          _unitLabel.text = context.l10n.quant_unit_ml;
          _quantTarget = 2000;
          _quantIncrement = 250;
          break;
        case QuantKind.reading:
          _unitLabel.text = context.l10n.quant_unit_pages;
          _quantTarget = 20;
          _quantIncrement = 1;
          break;
        case QuantKind.time:
          _unitLabel.text = context.l10n.unit_min_short;
          _quantTarget = 30;
          _quantIncrement = 5;
          break;
        case QuantKind.generic:
          break;
      }
    });
  }

  Future<void> _submit() async {
    final controller = context.read<HabitsController>();
    final name = _name.text.trim();
    final description = _description.text.trim();
    final quantitative = _kind == HabitKind.quantitative;
    final negative = _kind == HabitKind.negative;
    final dailyCost = negative
        ? double.tryParse(_dailyCost.text.trim().replaceAll(',', '.')) ?? 0
        : 0.0;
    final interval = negative ? HabitInterval.daily : _interval;
    final frequency = negative ? 1 : _frequency;
    final fromLastDone =
        interval == HabitInterval.everyXDays && _fromLastDone;
    final monthWeekday = interval == HabitInterval.everyXDays &&
        _scheduleUnit == ScheduleUnit.months &&
        !fromLastDone &&
        _monthWeekday;
    final substeps = _kind == HabitKind.positive
        ? _substeps.where((s) => s.title.trim().isNotEmpty).toList()
        : <Substep>[];

    if (widget.isEditing) {
      await controller.update(
        widget.habit!.copyWith(
          name: name,
          icon: _icon,
          category: _category,
          description: description,
          color: _color,
          interval: interval,
          targetFrequency: frequency,
          scheduleWeekdays: negative ? const [] : _scheduleWeekdays,
          weeklyDays: interval == HabitInterval.weekly && !negative
              ? _weeklyDays
              : const [],
          scheduleEvery: negative ? 2 : _scheduleEvery,
          scheduleUnit: negative ? ScheduleUnit.days : _scheduleUnit,
          scheduleStart: _scheduleStart,
          clearScheduleStart: _scheduleStart == null,
          fromLastDone: fromLastDone,
          monthWeekday: monthWeekday,
          reminders: _reminders,
          soundUri: _sound.uri,
          soundName: _sound.title,
          coverPath: _cover,
          coverClarity: _coverClarity,
          dailyCost: dailyCost,
          trackSpent: negative && _trackSpent,
          cleanGoal: negative ? _cleanGoal : 0,
          totalGoal: negative ? 0 : _totalGoal,
          perDayTarget: quantitative ? (_noGoal ? 0 : _quantTarget) : widget.habit!.perDayTarget,
          unitLabel: quantitative ? _quantUnit : widget.habit!.unitLabel,
          incrementAmount:
              quantitative ? _quantIncrement : widget.habit!.incrementAmount,
          quantKind: quantitative ? _quantKind : widget.habit!.quantKind,
          bookCoverPath: quantitative ? _bookCover : widget.habit!.bookCoverPath,
          bookPages: _readsBook ? _bookPages : 0,
          tracking: _tracking,
          keepReminding: _keepsReminding && _keepReminding,
          anyAmount: quantitative && _anyAmount && !_atMost,
          atMost: quantitative && _atMost,
          anySteps: substeps.isNotEmpty && _anySteps,
          stepsNeeded: _stepsNeeded.clamp(1, substeps.isEmpty ? 1 : substeps.length),
          difficulty: _difficulty,
          startMinute: negative ? -1 : _startMinute,
          durationMinutes: negative ? 0 : _durationMinutes,
          moreTimes: negative || _startMinute < 0 ? const [] : _moreTimes,
          substeps: substeps,
          createdAt: negative &&
                  _avoidSince != null &&
                  _avoidSince != widget.habit!.createdAt.atMidnight
              ? _avoidSince
              : null,
        ).rememberGoal(widget.habit!).keepBook(widget.habit!),
      );
    } else {
      final template = widget.template;
      final cover = template != null && _cover == template.coverPath
          ? await CoverStorage.clone(_cover)
          : _cover;
      final bookCover = template != null && _bookCover == template.bookCoverPath
          ? await CoverStorage.clone(_bookCover)
          : _bookCover;
      await controller.create(
        name: name,
        icon: _icon,
        category: _category,
        description: description,
        color: _color.toARGB32(),
        interval: interval,
        targetFrequency: frequency,
        scheduleWeekdays: negative ? const [] : _scheduleWeekdays,
        weeklyDays: interval == HabitInterval.weekly && !negative
            ? _weeklyDays
            : const [],
        scheduleEvery: negative ? 2 : _scheduleEvery,
        scheduleUnit: negative ? ScheduleUnit.days : _scheduleUnit,
        scheduleStart: _scheduleStart,
        fromLastDone: fromLastDone,
        monthWeekday: monthWeekday,
        reminders: _reminders,
        soundUri: _sound.uri,
        soundName: _sound.title,
        coverPath: cover,
        coverClarity: _coverClarity,
        kind: _kind,
        dailyCost: dailyCost,
        trackSpent: negative && _trackSpent,
        cleanGoal: negative ? _cleanGoal : 0,
        totalGoal: negative ? 0 : _totalGoal,
        perDayTarget: quantitative ? (_noGoal ? 0 : _quantTarget) : 1,
        unitLabel: quantitative ? _quantUnit : '',
        incrementAmount: quantitative ? _quantIncrement : 1,
        quantKind: quantitative ? _quantKind : QuantKind.generic,
        bookCoverPath: quantitative ? bookCover : '',
        bookPages: _readsBook ? _bookPages : 0,
        tracking: _tracking,
        keepReminding: _keepsReminding && _keepReminding,
        anyAmount: quantitative && _anyAmount && !_atMost,
        atMost: quantitative && _atMost,
        anySteps: substeps.isNotEmpty && _anySteps,
        stepsNeeded: _stepsNeeded.clamp(1, substeps.isEmpty ? 1 : substeps.length),
        difficulty: _difficulty,
        startMinute: negative ? -1 : _startMinute,
        durationMinutes: negative ? 0 : _durationMinutes,
        moreTimes: negative || _startMinute < 0 ? const [] : _moreTimes,
        substeps: substeps,
        restDays: template?.restDays ?? const [],
        createdAt: negative ? _avoidSince : null,
      );
    }
    AppNavigator.pop();
  }

  Future<void> _pickCover() async {
    final dest = await CoverStorage.pick();
    if (dest != null && mounted) setState(() => _cover = dest);
  }

  Future<void> _pickBookCover() async {
    final dest = await CoverStorage.pick();
    if (dest != null && mounted) setState(() => _bookCover = dest);
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: context.l10n.archive_habit,
      message: context.l10n.archive_habit_body(widget.habit!.name),
      confirmLabel: context.l10n.archive,
      icon: LucideIcons.archive,
    );
    if (confirmed == true && mounted) {
      await context.read<HabitsController>().archive(widget.habit!.id);
      AppNavigator.pop(true);
    }
  }

  Future<void> _addReminder() async {
    final granted = await NotificationService().requestPermissions();
    if (!granted) {
      if (mounted) AppSnackbar.error(context, context.l10n.permission_required);
      return;
    }
    if (!mounted) return;
    final reminder = await _reminderSheet(null);
    if (reminder != null) setState(() => _reminders.add(reminder));
  }

  Future<Reminder?> _reminderSheet(Reminder? initial) {
    return showModalBottomSheet<Reminder>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ReminderEditorSheet(
        initial: initial,
        followsHabit: _remindersFollowHabit,
        canFollowMisses:
            Habit.missFollowable(_kind, _interval, tracking: _tracking),
      ),
    );
  }

  Future<void> _editReminder(Reminder reminder) async {
    final updated = await _reminderSheet(reminder);
    if (updated == null) return;
    setState(() {
      final index = _reminders.indexWhere((r) => r.id == reminder.id);
      if (index == -1) {
        _reminders.add(updated);
      } else {
        _reminders[index] = updated;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final form = GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      excludeFromSemantics: true,
      child: _buildClassic(context),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: form,
    );
  }

  List<Widget> _soundRow({bool compact = false}) => [
        if (ReminderSounds.supported && _reminders.isNotEmpty) ...[
          SizedBox(height: compact ? 7 : 8),
          ReminderSoundRow(
            name: _sound.title,
            compact: compact,
            onTap: () => pickReminderSound(
              context,
              uri: _sound.uri,
              onChanged: (sound) => setState(() => _sound = sound),
            ),
          ),
        ],
      ];

  bool get _keepsReminding =>
      _kind != HabitKind.negative &&
      _reminders.isNotEmpty &&
      context.read<SettingsController>().quietWhenDone;

  List<Widget> _keepRow({bool compact = false}) => [
        if (_keepsReminding) ...[
          SizedBox(height: compact ? 7 : 8),
          HabitFlagToggle(
            icon: LucideIcons.bellRing,
            title: context.l10n.keep_reminding,
            hint: context.l10n.keep_reminding_sub,
            value: _keepReminding,
            color: _color,
            compact: compact,
            onChanged: (v) => setState(() => _keepReminding = v),
          ),
        ],
      ];

  Widget _avoidSinceRow() => ScheduleStartRow(
        start: _avoidSince ?? AppClock.today(),
        since: true,
        onChanged: (day) => setState(() => _avoidSince = day),
      );

  Widget _totalGoalField({bool compact = false}) => TotalGoalField(
        goal: _totalGoal,
        compact: compact,
        unit: _kind == HabitKind.quantitative ? _quantUnit : '',
        label: (value) => goalAmount(
          context,
          kind: _kind,
          time: _quantKind == QuantKind.time,
          unit: _quantUnit,
          value: value,
        ),
        color: _color,
        onChanged: (value) => setState(() => _totalGoal = value),
      );

  bool get _readsBook =>
      _kind == HabitKind.quantitative && _quantKind == QuantKind.reading;

  Widget _bookPagesField({bool compact = false}) => BookPagesField(
        pages: _bookPages,
        unit: _quantUnit,
        compact: compact,
        color: _color,
        onChanged: (value) => setState(() => _bookPages = value),
      );

  String get _quantUnit => _quantKind == QuantKind.time
      ? context.l10n.unit_min_short
      : _unitLabel.text.trim();

  double get _quantStep => switch (_quantKind) {
        QuantKind.water => 50,
        QuantKind.time => 5,
        _ => 1,
      };

  Widget _buildClassic(BuildContext context) {
    final title =
        widget.isEditing ? context.l10n.edit_habit : context.l10n.new_habit;
    return Scaffold(
        appBar: AppBar(
          title: Text(title),
          leading: IconButton(
            icon: const Icon(LucideIcons.x),
            onPressed: _close,
          ),
          actions: [
            if (widget.isEditing)
              IconButton(
                icon: Icon(LucideIcons.archive, color: context.tokens.danger),
                onPressed: _confirmDelete,
              ),
            TextButton(
              onPressed: _save,
              child: Text(
                context.l10n.save,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: TopFade(controller: _scroll, child: ListView(
          controller: _scroll,
          padding: context.pagePadding(16, 16, 16, 16),
          children: [
            HabitPreview(
              icon: _icon,
              color: _color,
              name: _name.text.trim(),
            ),
            const SizedBox(height: 20),
            SectionLabel(context.l10n.name),
            AppTextField(
              hint: context.l10n.name_hint,
              controller: _name,
              focusNode: _nameFocus,
              autofocus: _copying,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),
            SectionLabel(context.l10n.description),
            AppTextField(
              hint: context.l10n.description_hint,
              controller: _description,
            ),
            const SizedBox(height: 20),
            SectionLabel(context.l10n.habit_kind),
            KindSelector(
              kind: _kind,
              locked: _kindLocked,
              onChanged: (kind) => setState(() => _kind = kind),
            ),
            if (_kind == HabitKind.quantitative) ...[
              const SizedBox(height: 12),
              QuantitativeFields(
                quantKind: _quantKind,
                unitController: _unitLabel,
                unitFocus: _unitFocus,
                target: _quantTarget,
                increment: _quantIncrement,
                      color: _color,
                onPresetSelected: _applyQuantPreset,
                      onUnitChanged: () => setState(() {}),
                onTargetChanged: (v) => setState(() => _quantTarget = v),
                onIncrementChanged: (v) => setState(() => _quantIncrement = v),
                showGoal: !_noGoal,
                step: _quantStep,
              ),
              const SizedBox(height: 12),
              FlagGroup(children: [
              NoGoalToggle(
                value: _noGoal,
                color: _color,
                onChanged: (v) => setState(() => _noGoal = v),
              ),
              if (!_noGoal) AtMostToggle(
                value: _atMost,
                color: _color,
                onChanged: (v) => setState(() => _atMost = v),
              ),
              if (!_noGoal && !_atMost) AnyAmountToggle(
                value: _anyAmount,
                color: _color,
                onChanged: (v) => setState(() => _anyAmount = v),
              ),
              ]),
              if (_quantKind == QuantKind.reading) ...[
                const SizedBox(height: 20),
                SectionLabel(context.l10n.book_cover),
                CoverPicker(
                  path: _bookCover,
                  color: _color,
                  onPick: _pickBookCover,
                  onRemove: () => setState(() => _bookCover = ''),
                ),
                const SizedBox(height: 12),
                _bookPagesField(),
              ],
            ],
            if (_kind == HabitKind.negative) ...[
              const SizedBox(height: 12),
              NegativeHint(color: _color),
              const SizedBox(height: 12),
              _avoidSinceRow(),
              const SizedBox(height: 12),
              CostField(controller: _dailyCost, color: _color),
              const SizedBox(height: 12),
              AvoidExtras(
                trackSpent: _trackSpent,
                cleanGoal: _cleanGoal,
                color: _color,
                onTrackSpent: (v) => setState(() => _trackSpent = v),
                onCleanGoal: (v) => setState(() => _cleanGoal = v),
              ),
            ],
            if (_kind != HabitKind.negative) ...[
              const SizedBox(height: 12),
              FlagGroup(children: [
              _totalGoalField(),
              ]),
            ],
            if (_kind != HabitKind.negative) ...[
              const SizedBox(height: 20),
              SectionLabel(context.l10n.frequency),
              IntervalSelector(
                interval: _interval,
                frequency: _frequency,
                weekdays: _scheduleWeekdays,
                weeklyDays: _weeklyDays,
                every: _scheduleEvery,
                unit: _scheduleUnit,
                onIntervalChanged: (interval) => setState(() {
                  _interval = interval;
                  _frequency = switch (interval) {
                    HabitInterval.weekly => _weeklyDays.isEmpty
                        ? 3
                        : (_weeklyDays.length < 3 ? _weeklyDays.length : 3),
                    HabitInterval.monthly => 10,
                    _ => 1,
                  };
                }),
                onFrequencyChanged: (value) =>
                    setState(() => _frequency = value),
                onWeekdaysChanged: (days) =>
                    setState(() => _scheduleWeekdays = days),
                onWeeklyDaysChanged: _pickWeeklyDays,
                onEveryChanged: (v) => setState(() => _scheduleEvery = v),
                onUnitChanged: _pickUnit,
                start: _startShown,
                onStartChanged: (day) => setState(() => _scheduleStart = day),
              ),
              if (_interval == HabitInterval.everyXDays) ...[
                const SizedBox(height: 8),
                FlagGroup(children: [
                FromLastDoneToggle(
                  value: _fromLastDone,
                  color: _color,
                  onChanged: (v) => setState(() => _fromLastDone = v),
                ),
                if (_monthly) MonthWeekdayToggle(
                    value: _monthWeekday,
                    start: _startShown,
                    color: _color,
                    onChanged: (v) => setState(() => _monthWeekday = v),
                  ),
                ]),
              ],
              if (_noDays) _NoDaysHint(key: _noDaysKey),
            ],
            if (_kind != HabitKind.negative) ...[
              const SizedBox(height: 20),
              SectionLabel(context.l10n.habit_time),
              HabitTimeFields(
                startMinute: _startMinute,
                durationMinutes: _durationMinutes,
                color: _color,
                onChanged: (start, duration) => setState(() {
                  _startMinute = start;
                  _durationMinutes = duration;
                }),
                more: _moreTimes,
                onMore: (times) => setState(() => _moreTimes = times),
              ),
            ],
            const SizedBox(height: 20),
            SectionLabel(context.l10n.reminders),
            for (final reminder in _reminders)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ReminderTile(
                  reminder: reminder,
                  followsHabit: _remindersFollowHabit,
                  onEdit: () => _editReminder(reminder),
                  onDelete: () =>
                      setState(() => _reminders.remove(reminder)),
                ),
              ),
            AddReminderButton(onTap: _addReminder),
            ..._soundRow(),
            ..._keepRow(),
            if (_kind == HabitKind.positive) ...[
              const SizedBox(height: 20),
              SectionLabel(context.l10n.checklist),
              SubstepsEditor(
                substeps: _substeps,
                color: _color,
                onChanged: (list) => setState(() => _substeps = list),
              ),
              const SizedBox(height: 12),
              AnyStepsToggle(
                value: _anySteps,
                color: _color,
                onChanged: (v) => setState(() => _anySteps = v),
                needed: _stepsNeeded,
                total: _substeps.length,
                onNeeded: (n) => setState(() => _stepsNeeded = n),
              ),
            ],
            if (_offersTracking || _offersDifficulty) ...[
              const SizedBox(height: 20),
              FlagGroup(children: [
              if (_offersTracking) TrackingToggle(
                value: _tracking,
                color: _color,
                onChanged: (v) => setState(() => _tracking = v),
              ),
              if (_offersDifficulty) DifficultyPicker(
                value: _difficulty,
                color: _color,
                onChanged: (v) => setState(() => _difficulty = v),
              ),
              ]),
            ],
            const SizedBox(height: 20),
            SectionLabel(context.l10n.category),
            CategoryPicker(
              selected: _category,
              onSelected: (c) => setState(() => _category = c),
            ),
            const SizedBox(height: 20),
            SectionLabel(context.l10n.icon),
            IconPicker(
              selected: _icon,
              color: _color.shownIn(context),
              onSelected: (icon) => setState(() => _icon = icon),
            ),
            const SizedBox(height: 20),
            SectionLabel(context.l10n.color),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ColorPicker(
                  selected: _color,
                  onSelected: (c) => setState(() => _color = c),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SectionLabel(context.l10n.cover_image),
            CoverPicker(
              path: _cover,
              color: _color,
              clarity: _coverClarity,
              onPick: _pickCover,
              onRemove: () => setState(() => _cover = ''),
            ),
            if (_cover.isNotEmpty)
              CoverClarity(
                value: _coverClarity,
                color: _color,
                onChanged: (value) => setState(() => _coverClarity = value),
              ),
            const SizedBox(height: 24),
          ],
        )),
    );
  }
}

class _NoDaysHint extends StatelessWidget {
  const _NoDaysHint({super.key});

  @override
  Widget build(BuildContext context) {
    final color = context.tokens.danger;
    return Padding(
      padding: const EdgeInsets.only(top: 10, left: 4),
      child: Row(
        children: [
          Icon(LucideIcons.circleAlert, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              context.l10n.pick_one_day,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
