import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/database/app_database.dart';
import '../../challenges/models/reading_summary.dart';

class ReaderRepository {
  ReaderRepository(this.store);
  final AppDatabase store;
  Future<Map<String, Object?>?> download(int profile, String book) async =>
      (await (await store.database).query(
        'downloads',
        where: 'profile_id=? AND book_id=?',
        whereArgs: [profile, book],
      )).firstOrNull;
  Future<List<Map<String, Object?>>> downloads(int profile) async =>
      (await store.database).rawQuery(
        '''SELECT d.*, b.title, b.author FROM downloads d
      JOIN books b ON b.id=d.book_id WHERE d.profile_id=? ORDER BY d.downloaded_at DESC''',
        [profile],
      );
  Future<void> saveDownload(
    int profile,
    String book,
    String path,
    int bytes,
  ) async {
    await (await store.database).transaction((tx) async {
      final values = <String, Object?>{
        'relative_path': path,
        'bytes': bytes,
        'downloaded_at': DateTime.now().toIso8601String(),
      };
      final updated = await tx.update(
        'downloads',
        values,
        where: 'profile_id=? AND book_id=?',
        whereArgs: [profile, book],
      );
      if (updated == 0) {
        await tx.insert('downloads', {
          'profile_id': profile,
          'book_id': book,
          ...values,
        });
      }
    });
  }

  Future<void> deleteDownload(int profile, String book) async =>
      (await store.database).delete(
        'downloads',
        where: 'profile_id=? AND book_id=?',
        whereArgs: [profile, book],
      );
  Future<Map<String, Object?>?> progress(int profile, String book) async =>
      (await (await store.database).query(
        'reading_progress',
        where: 'profile_id=? AND book_id=?',
        whereArgs: [profile, book],
      )).firstOrNull;
  Future<void> checkpoint(
    int profile,
    String book,
    int chapter,
    int paragraph,
    double fraction, {
    int seconds = 0,
    DateTime? started,
    bool completed = false,
  }) async {
    final now = DateTime.now();
    await (await store.database).transaction((tx) async {
      final values = <String, Object?>{
        'chapter': chapter,
        'paragraph': paragraph,
        'fraction': fraction.clamp(0, 1),
        'updated_at': now.toIso8601String(),
      };
      final updated = await tx.update(
        'reading_progress',
        values,
        where: 'profile_id=? AND book_id=?',
        whereArgs: [profile, book],
      );
      if (updated == 0) {
        await tx.insert('reading_progress', {
          'profile_id': profile,
          'book_id': book,
          ...values,
        });
      }
      if (seconds > 0) {
        // Split midnight sessions into local calendar days for honest streaks.
        var cursor = started ?? now.subtract(Duration(seconds: seconds));
        var remaining = seconds;
        while (remaining > 0) {
          final midnight = DateTime(cursor.year, cursor.month, cursor.day + 1);
          final chunk = remaining.clamp(
            0,
            midnight.difference(cursor).inSeconds.clamp(1, 86400),
          );
          await tx.insert('reading_sessions', {
            'profile_id': profile,
            'book_id': book,
            'started_at': cursor.toIso8601String(),
            'day': localDay(cursor),
            'seconds': chunk,
          });
          remaining -= chunk;
          cursor = cursor.add(Duration(seconds: chunk));
        }
      }
      if (completed) {
        await tx.rawUpdate(
          "UPDATE libraries SET status='Completed',completed_at=COALESCE(completed_at,?) WHERE profile_id=? AND book_id=?",
          [now.toIso8601String(), profile, book],
        );
      } else {
        await tx.rawUpdate(
          "UPDATE libraries SET status='Reading' WHERE profile_id=? AND book_id=? AND status='Want to Read'",
          [profile, book],
        );
      }
    });
  }

  Future<List<Map<String, Object?>>> bookmarks(
    int profile,
    String book,
  ) async => (await store.database).query(
    'bookmarks',
    where: 'profile_id=? AND book_id=?',
    whereArgs: [profile, book],
    orderBy: 'chapter,paragraph',
  );
  Future<void> addBookmark(
    int profile,
    String book,
    int chapter,
    int paragraph,
    String label,
  ) async => (await store.database).insert('bookmarks', {
    'profile_id': profile,
    'book_id': book,
    'chapter': chapter,
    'paragraph': paragraph,
    'label': label,
    'created_at': DateTime.now().toIso8601String(),
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  Future<void> deleteBookmark(int profile, int id) async =>
      (await store.database).delete(
        'bookmarks',
        where: 'profile_id=? AND id=?',
        whereArgs: [profile, id],
      );
}
