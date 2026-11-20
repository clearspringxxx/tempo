import 'package:flutter/foundation.dart';
import 'package:tempo/core/database/local_store.dart';
import 'package:tempo/core/utils/cover_storage.dart';

class ImageCleanupService {
  const ImageCleanupService._();

  static Set<String> inUse() {
    final used = <String>{};
    for (final habit in LocalStore.readHabits().values) {
      used.add(habit.coverPath);
      used.add(habit.bookCoverPath);
    }
    used.remove('');
    return used;
  }

  static Future<void> run() async {
    try {
      final freed = await CoverStorage.sweep(inUse());
      if (freed > 0) debugPrint('Freed $freed bytes of unused images');
      await CoverStorage.clearPickerCache();
    } catch (e) {
      debugPrint('Image cleanup skipped: $e');
    }
  }
}
