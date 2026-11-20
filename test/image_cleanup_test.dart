import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tempo/core/database/local_store.dart';
import 'package:tempo/core/utils/app_dirs.dart';
import 'package:tempo/core/utils/cover_storage.dart';
import 'package:tempo/features/habits/state/habits_controller.dart';
import 'package:tempo/services/image_cleanup_service.dart';

import 'support/app_harness.dart';

Future<String> _image(String folder, String name, {int bytes = 32}) async {
  final docs = await appDataDir();
  final dir = Directory('${docs.path}/$folder');
  dir.createSync(recursive: true);
  final file = File('${dir.path}/$name')
    ..writeAsBytesSync(List.filled(bytes, 0));
  return file.path;
}

Future<String> _loose(String name) async {
  final docs = await appDataDir();
  final file = File('${docs.path}/$name')..writeAsBytesSync(const [0]);
  return file.path;
}

void main() {
  useEmptyStore();

  test('the sweep keeps every image the app still points at', () async {
    final cover = await _image('covers', 'cover.jpg');
    final book = await _image('covers', 'book.jpg');

    await LocalStore.writeHabit(
      testHabit(id: 'a', name: 'Read')
          .copyWith(coverPath: cover, bookCoverPath: book),
    );

    final freed = await CoverStorage.sweep(ImageCleanupService.inUse());

    expect(freed, 0);
    for (final path in [cover, book]) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test('the sweep clears what nothing points at', () async {
    final orphans = [
      await _image('covers', 'old.jpg', bytes: 10),
      await _image('covers', 'old2.jpg', bytes: 10),
    ];

    final freed = await CoverStorage.sweep(ImageCleanupService.inUse());

    expect(freed, 20);
    for (final path in orphans) {
      expect(File(path).existsSync(), isFalse, reason: path);
    }
  });

  test('the sweep never touches anything outside its folders', () async {
    final profile = await _loose('profile_1.jpg');
    final background = await _loose('bg_1.jpg');
    final icon = await _image('widget_icons', 'activity.png');

    await CoverStorage.sweep(ImageCleanupService.inUse());

    expect(File(profile).existsSync(), isTrue);
    expect(File(background).existsSync(), isTrue);
    expect(File(icon).existsSync(), isTrue);
  });

  test('a half loaded store never wipes the images', () async {
    final photo = await _image('covers', 'kept.jpg');

    await CoverStorage.sweep({photo});

    expect(File(photo).existsSync(), isTrue);
  });

  test('deleting one image leaves the gallery alone', () async {
    final gone = await _image('covers', 'gone.jpg');
    final kept = await _image('covers', 'kept.jpg');

    await CoverStorage.forget(gone);

    expect(File(gone).existsSync(), isFalse);
    expect(File(kept).existsSync(), isTrue);
  });

  test('an image outside our folders is never deleted', () async {
    final outside = await _loose('somebody_elses.jpg');

    await CoverStorage.forget(outside);

    expect(File(outside).existsSync(), isTrue);
  });

  test('deleting a habit takes its cover with it', () async {
    final cover = await _image('covers', 'cover.jpg');
    final other = await _image('covers', 'other.jpg');
    await LocalStore.writeHabit(
      testHabit(id: 'a', name: 'Read').copyWith(coverPath: cover),
    );
    await LocalStore.writeHabit(
      testHabit(id: 'b', name: 'Write').copyWith(coverPath: other),
    );

    await HabitsController().remove('a');

    expect(File(cover).existsSync(), isFalse);
    expect(File(other).existsSync(), isTrue);
  });
}
