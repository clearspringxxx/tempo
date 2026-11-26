import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tempo/app/app_lock_pin.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/app/theme/app_palette.dart';
import 'package:tempo/app/theme/color_themes.dart';
import 'package:tempo/core/database/local_store.dart';
import 'package:tempo/core/extensions/date_extensions.dart';
import 'package:tempo/core/utils/money_format.dart';
import 'package:tempo/core/widgets/celebration_overlay.dart';
import 'package:tempo/services/app_icon_service.dart';
import 'package:tempo/services/backup_service.dart';

Locale localeFromCode(String code) {
  final parts = code.split(RegExp('[_-]'));
  String? script;
  String? country;
  for (final part in parts.skip(1)) {
    if (part.length == 4) {
      script = part;
    } else if (part.isNotEmpty) {
      country = part;
    }
  }
  return Locale.fromSubtags(
    languageCode: parts.first,
    scriptCode: script,
    countryCode: country,
  );
}

class SettingsController extends ChangeNotifier {
  SettingsController() {
    _load();
    unawaited(AppIconService.apply(_appIcon));
    if (_autoBackup > 0) Future.microtask(runAutoBackup);
  }

  Future<void> reloadFromStore() async {
    _load();
    notifyListeners();
  }

  void _load() {
    _themeMode = ThemeMode.values[LocalStore.setting('themeMode', 0)];
    _weekStart = LocalStore.setting('weekStart', 1);
    Habit.weekStart = _weekStart;
    _onboardingDone = LocalStore.setting('onboardingDone', false);
    _localeCode = LocalStore.setting('locale', '');
    _appBackground = LocalStore.setting('appBackground', 2);
    _bgImage = LocalStore.setting('bgImage', '');
    _checkStyle = LocalStore.setting('checkStyle', 0);
    _profileName = LocalStore.setting('profileName', '');
    _currency = LocalStore.setting('currency', defaultCurrencySymbol());
    _profilePhoto = LocalStore.setting('profilePhoto', '');
    final storedIcon = LocalStore.setting('appIcon', 0);
    _appIcon = storedIcon == 1 ? 1 : 0;
    _accentColor = LocalStore.setting('accentColor', AppPalette.brand.toARGB32());
    _colorTheme = LocalStore.setting('colorTheme', '');
    _customTheme = ColorTheme.custom(LocalStore.settingMap('customTheme'));
    _heatmapMode = LocalStore.setting('heatmapMode', 0);
    _todayCategory = LocalStore.setting('todayCategory', '');
    _heatmapPath = LocalStore.setting('heatmapPath', false);
    _heatmapRolling = LocalStore.setting('heatmapRolling', false);
    _consistencyPeriod = LocalStore.setting('consistencyPeriod', 2);
    _planMonth = LocalStore.setting('planMonth', false);
    _swipeCards = LocalStore.setting('swipeCards', false);
    _checkSound = LocalStore.setting('checkSound', false);
    _compactCards = LocalStore.setting('compactCards', false);
    _glassEffects = LocalStore.setting('glassEffects', true);
    _animations = LocalStore.setting('animations', true);
    _sortCompletedLast = LocalStore.setting('sortCompletedLast', true);
    _todayOnly = LocalStore.setting('todayOnly', false);
    _hideDone = LocalStore.setting('hideDone', false);
    _hideTracking = LocalStore.setting('hideTracking', false);
    _hideClean = LocalStore.setting('hideClean', false);
    _trackingOption = LocalStore.setting('trackingOption', false);
    _showTodayProgress = LocalStore.setting('showTodayProgress', true);
    _quietWhenDone = LocalStore.setting('quietWhenDone', true);
    _difficultyOption = LocalStore.setting('difficultyOption', false);
    Habit.weighDifficulty = _difficultyOption;
    _secondChances = LocalStore.setting('secondChances', true);
    Habit.secondChances = _secondChances;
    _appLockMode = LocalStore.setting('appLockMode', 0);
    _quoteSource = LocalStore.setting('quoteSource', 0);
    _customQuotes =
        List<String>.from(LocalStore.setting('customQuotes', const <String>[]));
    _habitLinks = LocalStore.setting('habitLinks', false);
    _celebration = CelebrationStyle.values[LocalStore.setting('celebration', 0)
        .clamp(0, CelebrationStyle.values.length - 1)];
    _appLock = LocalStore.setting('appLock', false);
    _appLockDelay = LocalStore.setting('appLockDelay', 0);
    _dayCutoff = LocalStore.setting('dayCutoff', 0);
    AppClock.cutoffHour = _dayCutoff;
    _startDate = _loadStartDate();
    Habit.startFloor = _startDate;
    _autoBackup = LocalStore.setting('autoBackup', 0);
    _autoBackupAt = LocalStore.setting('autoBackupAt', '');
    _autoBackupFolder = LocalStore.setting('autoBackupFolder', '');
    _readableCopy = LocalStore.setting('readableCopy', true);
    _autoSync = LocalStore.setting('autoSync', false);
  }

  late ThemeMode _themeMode;
  late int _weekStart;
  late bool _onboardingDone;
  late String _localeCode;
  late int _appBackground;
  late String _bgImage;
  late int _checkStyle;
  late String _profileName;
  late String _currency;
  late String _profilePhoto;
  late int _appIcon;
  late int _accentColor;
  late String _colorTheme;
  ColorTheme? _customTheme;
  late int _heatmapMode;
  late String _todayCategory;
  late bool _heatmapPath;
  late bool _heatmapRolling;
  late int _consistencyPeriod;
  late bool _planMonth;
  late bool _swipeCards;
  late bool _checkSound;
  late bool _compactCards;
  late bool _glassEffects;
  late bool _animations;
  late bool _sortCompletedLast;
  late bool _todayOnly;
  late bool _hideDone;
  late bool _hideTracking;
  late bool _hideClean;
  late bool _trackingOption;
  late bool _showTodayProgress;
  late bool _quietWhenDone;
  late bool _difficultyOption;
  late bool _secondChances;
  late int _appLockMode;
  late int _quoteSource;
  late List<String> _customQuotes;
  late bool _habitLinks;
  late CelebrationStyle _celebration;
  late bool _appLock;
  late int _appLockDelay;
  late int _dayCutoff;
  late DateTime _startDate;
  late int _autoBackup;
  late String _autoBackupAt;
  late String _autoBackupFolder;
  late bool _readableCopy;
  late bool _autoSync;


  ThemeMode get themeMode => _themeMode;
  int get weekStart => _weekStart;
  bool get onboardingDone => _onboardingDone;
  String get localeCode => _localeCode;
  Locale? get locale => _localeCode.isEmpty ? null : localeFromCode(_localeCode);

  int get appBackground => _appBackground;

  String get bgImage => _bgImage;

  int get checkStyle => _checkStyle;
  bool get isCircleCheck => _checkStyle == 1;

  String get currency => _currency;

  Future<void> setCurrency(String value) async {
    _currency = value;
    await LocalStore.writeSetting('currency', value);
    notifyListeners();
  }

  String get profileName => _profileName;
  String get profilePhoto => _profilePhoto;

  int get appIcon => _appIcon;

  Color get accentColor => Color(_accentColor);

  Future<void> setAccentColor(Color color) async {
    _accentColor = color.toARGB32();
    await LocalStore.writeSetting('accentColor', _accentColor);
    notifyListeners();
  }

  ColorTheme? get colorTheme => _colorTheme == ColorTheme.customId
      ? _customTheme
      : ColorTheme.byId(_colorTheme);

  ColorTheme? get customTheme => _customTheme;

  Future<void> setCustomTheme(ThemeColors light, ThemeColors dark) async {
    final saved = {'light': light.toMap(), 'dark': dark.toMap()};
    _customTheme = ColorTheme.custom(saved);
    _colorTheme = ColorTheme.customId;
    await LocalStore.writeSetting('customTheme', saved);
    await LocalStore.writeSetting('colorTheme', _colorTheme);
    notifyListeners();
  }

  Future<void> setColorTheme(ColorTheme? theme) async {
    _colorTheme = theme?.id ?? '';
    await LocalStore.writeSetting('colorTheme', _colorTheme);
    notifyListeners();
  }

  int get heatmapMode => _heatmapMode;

  bool get heatmapPath => _heatmapPath;

  bool get heatmapRolling => _heatmapRolling;

  Future<void> setHeatmapRolling(bool value) async {
    _heatmapRolling = value;
    await LocalStore.writeSetting('heatmapRolling', value);
    notifyListeners();
  }

  Future<void> setHeatmapPath(bool value) async {
    _heatmapPath = value;
    await LocalStore.writeSetting('heatmapPath', value);
    notifyListeners();
  }

  int get consistencyPeriod => _consistencyPeriod;

  Future<void> setConsistencyPeriod(int value) async {
    _consistencyPeriod = value;
    await LocalStore.writeSetting('consistencyPeriod', value);
    notifyListeners();
  }

  Future<void> setHeatmapMode(int value) async {
    _heatmapMode = value;
    await LocalStore.writeSetting('heatmapMode', value);
    notifyListeners();
  }

  String get todayCategory => _todayCategory;

  Future<void> setTodayCategory(String value) async {
    _todayCategory = value;
    await LocalStore.writeSetting('todayCategory', value);
  }

  bool get planMonth => _planMonth;

  Future<void> setPlanMonth(bool value) async {
    _planMonth = value;
    await LocalStore.writeSetting('planMonth', value);
  }

  bool get swipeCards => _swipeCards;

  Future<void> setSwipeCards(bool value) async {
    _swipeCards = value;
    await LocalStore.writeSetting('swipeCards', value);
    notifyListeners();
  }

  bool get checkSound => _checkSound;

  Future<void> setCheckSound(bool value) async {
    _checkSound = value;
    await LocalStore.writeSetting('checkSound', value);
    notifyListeners();
  }

  bool get compactCards => _compactCards;

  Future<void> setCompactCards(bool value) async {
    _compactCards = value;
    await LocalStore.writeSetting('compactCards', value);
    notifyListeners();
  }

  bool get glassEffects => _glassEffects;

  Future<void> setGlassEffects(bool value) async {
    _glassEffects = value;
    await LocalStore.writeSetting('glassEffects', value);
    notifyListeners();
  }

  bool get animations => _animations;

  Future<void> setAnimations(bool value) async {
    _animations = value;
    await LocalStore.writeSetting('animations', value);
    notifyListeners();
  }

  bool get sortCompletedLast => _sortCompletedLast;
  bool get todayOnly => _todayOnly;
  bool get hideDone => _hideDone;
  bool get hideTracking => _hideTracking;
  bool get hideClean => _hideClean;

  bool get habitLinks => _habitLinks;

  int get appLockDelay => _appLockDelay;

  Future<void> setAppLockDelay(int seconds) async {
    _appLockDelay = seconds;
    await LocalStore.writeSetting('appLockDelay', seconds);
    notifyListeners();
  }

  CelebrationStyle get celebration => _celebration;

  Future<void> setCelebration(int index) async {
    _celebration = CelebrationStyle.values[index];
    await LocalStore.writeSetting('celebration', index);
    notifyListeners();
  }

  Future<void> setHabitLinks(bool value) async {
    _habitLinks = value;
    notifyListeners();
    await LocalStore.writeSetting('habitLinks', value);
  }

  bool get appLock => _appLock;

  Future<void> setAppLock(bool value) async {
    _appLock = value;
    await LocalStore.writeSetting('appLock', value);
    notifyListeners();
  }

  int get dayCutoff => _dayCutoff;

  DateTime get startDate => _startDate;

  /// First run gets today, upgrades keep the oldest record so no history is
  /// pushed behind the start date (and later wiped) by a default. Check-ins
  /// that arrive from a backup or another device can only exist before the
  /// floor when the floor was stored, so they pull it back too.
  DateTime _loadStartDate() {
    DateTime? stored;
    final raw = LocalStore.setting('startDate', '');
    if (raw.isNotEmpty) {
      try {
        stored = parseDayKey(raw);
      } catch (_) {
        // A broken value falls through to the computed default.
      }
    }

    DateTime? earliest;
    for (final habit in LocalStore.readHabits().values) {
      DateTime? began = stored == null ? habit.createdAt.atMidnight : null;
      for (final key in habit.completions.keys) {
        final day = parseDayKey(key);
        final current = began;
        if (current == null || day.isBefore(current)) began = day;
      }
      if (began == null) continue;
      if (earliest == null || began.isBefore(earliest)) earliest = began;
    }

    final floor = stored ?? earliest ?? AppClock.today();
    final settled = earliest != null && earliest.isBefore(floor) ? earliest : floor;
    if (raw != settled.dayKey) {
      unawaited(LocalStore.writeSetting('startDate', settled.dayKey));
    }
    return settled;
  }

  Future<void> setStartDate(DateTime day) async {
    _startDate = day.atMidnight;
    Habit.startFloor = _startDate;
    await LocalStore.writeSetting('startDate', _startDate.dayKey);
    notifyListeners();
  }

  Future<void> setDayCutoff(int hour) async {
    _dayCutoff = hour.clamp(0, 6);
    AppClock.cutoffHour = _dayCutoff;
    await LocalStore.writeSetting('dayCutoff', _dayCutoff);
    notifyListeners();
  }

  int get autoBackup => _autoBackup;
  DateTime? get autoBackupAt => DateTime.tryParse(_autoBackupAt);
  String get autoBackupFolder => _autoBackupFolder;

  bool get readableCopy => _readableCopy;

  Future<void> setReadableCopy(bool value) async {
    _readableCopy = value;
    await LocalStore.writeSetting('readableCopy', value);
    notifyListeners();
  }

  bool get autoSync => _autoSync;

  bool get syncsFolder =>
      _autoSync && _autoBackup > 0 && _autoBackupFolder.isNotEmpty;

  Future<void> setAutoSync(bool value) async {
    _autoSync = value;
    await LocalStore.writeSetting('autoSync', value);
    notifyListeners();
  }

  Future<void> setAutoBackup(int value) async {
    if (_autoBackup == value) return;
    _autoBackup = value;
    await LocalStore.writeSetting('autoBackup', value);
    notifyListeners();
    if (value > 0) await runAutoBackup(force: true);
  }

  Future<void> setAutoBackupFolder(String path) async {
    _autoBackupFolder = path;
    await LocalStore.writeSetting('autoBackupFolder', path);
    notifyListeners();
  }

  bool _backingUp = false;

  Future<bool> runAutoBackup({bool force = false, bool archive = true}) async {
    if (_autoBackup == 0 || _backingUp) return false;
    _backingUp = true;
    try {
      return await _backUp(force, archive);
    } finally {
      _backingUp = false;
    }
  }

  Future<bool> _backUp(bool force, bool archive) async {
    final last = autoBackupAt;
    if (!force && last != null) {
      final due = _autoBackup == 1
          ? last.add(const Duration(days: 1))
          : last.add(const Duration(days: 7));
      if (DateTime.now().isBefore(due)) return false;
    }
    final path = await BackupService.runAuto(
      folder: _autoBackupFolder,
      readable: _readableCopy,
      archive: archive,
    );
    if (path == null) return false;
    if (!archive) return true;
    _autoBackupAt = DateTime.now().toIso8601String();
    await LocalStore.writeSetting('autoBackupAt', _autoBackupAt);
    notifyListeners();
    return true;
  }

  bool get trackingOption => _trackingOption;

  Future<void> setTrackingOption(bool value) async {
    _trackingOption = value;
    await LocalStore.writeSetting('trackingOption', value);
    notifyListeners();
  }

  bool get showTodayProgress => _showTodayProgress;

  Future<void> setShowTodayProgress(bool value) async {
    _showTodayProgress = value;
    await LocalStore.writeSetting('showTodayProgress', value);
    notifyListeners();
  }

  bool get quietWhenDone => _quietWhenDone;

  Future<void> setQuietWhenDone(bool value) async {
    _quietWhenDone = value;
    await LocalStore.writeSetting('quietWhenDone', value);
    notifyListeners();
  }

  bool get difficultyOption => _difficultyOption;

  bool get secondChances => _secondChances;

  Future<void> setSecondChances(bool value) async {
    _secondChances = value;
    Habit.secondChances = value;
    await LocalStore.writeSetting('secondChances', value);
    notifyListeners();
  }

  Future<void> setDifficultyOption(bool value) async {
    _difficultyOption = value;
    Habit.weighDifficulty = value;
    await LocalStore.writeSetting('difficultyOption', value);
    notifyListeners();
  }

  int get appLockMode => _appLockMode;

  Future<void> setAppLockMode(int mode) async {
    _appLockMode = mode;
    await LocalStore.writeSetting('appLockMode', mode);
    notifyListeners();
  }

  bool get hasAppLockPin => AppLockPin.isSet;

  Future<String> saveAppLockPin(String pin) async {
    final code = await AppLockPin.save(pin);
    notifyListeners();
    return code;
  }

  Future<void> clearAppLockPin() async {
    await AppLockPin.clear();
    notifyListeners();
  }

  int get quoteSource => _quoteSource;

  List<String> get customQuotes => List.unmodifiable(_customQuotes);

  Future<void> setQuoteSource(int value) async {
    _quoteSource = value;
    await LocalStore.writeSetting('quoteSource', value);
    notifyListeners();
  }

  Future<void> addCustomQuote(String text) async {
    final quote = text.trim();
    if (quote.isEmpty || _customQuotes.contains(quote)) return;
    _customQuotes = [..._customQuotes, quote];
    await LocalStore.writeSetting('customQuotes', _customQuotes);
    notifyListeners();
  }

  Future<void> editCustomQuote(int index, String text) async {
    final quote = text.trim();
    if (index < 0 || index >= _customQuotes.length || quote.isEmpty) return;
    _customQuotes = [..._customQuotes]..[index] = quote;
    await LocalStore.writeSetting('customQuotes', _customQuotes);
    notifyListeners();
  }

  Future<void> removeCustomQuote(int index) async {
    if (index < 0 || index >= _customQuotes.length) return;
    _customQuotes = [..._customQuotes]..removeAt(index);
    await LocalStore.writeSetting('customQuotes', _customQuotes);
    notifyListeners();
  }

  Future<void> setSortCompletedLast(bool value) async {
    _sortCompletedLast = value;
    await LocalStore.writeSetting('sortCompletedLast', value);
    notifyListeners();
  }

  Future<void> setTodayOnly(bool value) async {
    _todayOnly = value;
    await LocalStore.writeSetting('todayOnly', value);
    notifyListeners();
  }

  Future<void> setHideDone(bool value) async {
    _hideDone = value;
    await LocalStore.writeSetting('hideDone', value);
    notifyListeners();
  }

  Future<void> setHideTracking(bool value) async {
    _hideTracking = value;
    await LocalStore.writeSetting('hideTracking', value);
    notifyListeners();
  }

  Future<void> setHideClean(bool value) async {
    _hideClean = value;
    await LocalStore.writeSetting('hideClean', value);
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    _localeCode = code;
    await LocalStore.writeSetting('locale', code);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await LocalStore.writeSetting('themeMode', mode.index);
    notifyListeners();
  }

  Future<void> setWeekStart(int weekday) async {
    _weekStart = weekday;
    Habit.weekStart = weekday;
    await LocalStore.writeSetting('weekStart', weekday);
    notifyListeners();
  }

  Future<void> setAppBackground(int value) async {
    _appBackground = value;
    await LocalStore.writeSetting('appBackground', value);
    notifyListeners();
  }

  Future<void> setBackgroundImage(String path) async {
    _bgImage = path;
    await LocalStore.writeSetting('bgImage', path);
    notifyListeners();
  }

  Future<void> setCheckStyle(int value) async {
    _checkStyle = value;
    await LocalStore.writeSetting('checkStyle', value);
    notifyListeners();
  }

  Future<void> setProfileName(String name) async {
    _profileName = name.trim();
    await LocalStore.writeSetting('profileName', _profileName);
    notifyListeners();
  }

  Future<void> setProfilePhoto(String path) async {
    _profilePhoto = path;
    await LocalStore.writeSetting('profilePhoto', path);
    notifyListeners();
  }

  Future<void> setAppIcon(int index) async {
    _appIcon = index.clamp(0, 1);
    await LocalStore.writeSetting('appIcon', _appIcon);
    notifyListeners();
    await AppIconService.apply(_appIcon);
  }

  Future<void> completeOnboarding() async {
    _onboardingDone = true;
    await LocalStore.writeSetting('onboardingDone', true);
    notifyListeners();
  }
}
