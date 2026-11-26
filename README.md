# Tempo

<p align="center">
  <img src="assets/icon_tri.png" width="96" alt="Tempo icon" />
</p>

<p align="center">
  <b>A local-first habit tracker for Android.</b><br />
  Build good habits, quit bad ones, and keep your data on your own device.
</p>

<p align="center">
  <a href="README.zh-CN.md">简体中文</a> · <b>English</b>
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.41%2B-02569B?logo=flutter&logoColor=white" />
  <img alt="Android 9+" src="https://img.shields.io/badge/Android-9.0%2B-3DDC84?logo=android&logoColor=white" />
  <img alt="GPL-3.0-only" src="https://img.shields.io/badge/License-GPL--3.0--only-blue" />
</p>

## Highlights

- **Local-first.** No account, no ads, no telemetry. Everything is stored on the device.
- **One starting point.** A single start date decides when plans and statistics begin for every habit.
- **Everything in one place.** The Habits tab groups every habit by category; add, edit and archive from there.
- **Habits that fit real life.** Daily, selected weekdays, *N* times per week or month, and every *X* days.
- **Plan ahead.** Give habits a time of day, browse any day in the Plan timeline, and check upcoming days in advance.
- **Clear feedback.** Streaks, weekly target rings, heatmaps, and week/month/year statistics with history.

## Features

### Habits

- Handled three ways: **build** a habit, **avoid** a bad one, or track a **measured** habit with goals and units.
- Flexible schedules, rest days, checklists, cover photos, and reminders.
- The **Habits** tab lists everything grouped by category, in the order you arrange your categories (long-press a category chip to reorder the groups). Adding, editing and archiving happens there.
- Weekly and monthly targets show a circular progress ring (e.g. 3×/week turns into 33% after the first check-in).
- Pre-complete future days from the Plan page when you know tomorrow will be busy.

### Start date

- One global start date decides when every habit's plans and statistics begin.
- Setting it after existing check-ins asks for confirmation and then clears the check-ins before it.
- Days before it show a short hint on Plan, and grey "Not started" cards on Today.

### Today & Plan

- Today only lists the habits due that day, with a quiet "nothing planned" state instead of a blank screen.
- The completed-this-week folds still behave as configured.
- Plan is a day timeline with a week/month strip: schedule habits by time, jump to any date, and see everything that is due.

### Statistics

- Week, month, and year views, each browsable through history.
- Completion counts, active days, completion rate, perfect days, streaks, weekday and time-of-day breakdowns, per-habit rankings, and trend charts.

### Data & privacy

- One-tap local export and import.
- Automatic backups to a folder of your choice.
- Optional folder-based sync between devices — no server involved.
- Optional app lock with biometrics or a PIN.
- English and Simplified Chinese, light/dark themes, accent colors, compact cards, celebration effects, and a choice of launcher icons.

## Getting started

### Requirements

- Flutter **3.41+** (Dart 3.11+)
- Android SDK with a device or emulator running Android 9.0 (API 28) or newer

### Run

```sh
flutter pub get
flutter run -d <android-device>
```

### Checks

```sh
flutter analyze
flutter test
```

### Release build

```sh
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

Release signing is optional. Add `android/key.properties` with your keystore details:

```properties
storeFile=/path/to/keystore.jks
storePassword=...
keyAlias=...
keyPassword=...
```

Without this file, the release build falls back to the debug signing key.

> **Windows note:** Flutter needs Developer Mode enabled to create plugin symlinks
> (Settings → System → For developers → Developer Mode).

## Project structure

```text
lib/
  app/         App shell, five-tab navigation, theme, app lock
  core/        Shared extensions, widgets, utilities, routing
  features/    habits (today, plan, habits, details), statistics, settings, onboarding
  services/    Notifications, backup, sync, sounds, app icon
  l10n/        ARB sources and generated localizations
test/          Widget and logic tests
android/       Android host project
```

## Localization

Strings live in `lib/l10n/app_en.arb` and `lib/l10n/app_zh.arb`.
Generated code is refreshed automatically on build, or manually with:

```sh
flutter gen-l10n
```

When changing copy, update both language files.

## Lineage & license

Tempo is derived from the open-source [Streak](https://github.com/InlitX/streak)
project by InlitX and has been trimmed to an Android-only, classic-UI app
(focus timer, notes/to-dos, home-screen widgets, gamification, vacation mode,
and other platforms were removed).

Licensed under **GPL-3.0-only**. See [LICENSE](LICENSE).
