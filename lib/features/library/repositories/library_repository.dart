import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/database/app_database.dart';
import '../../books/models/book.dart';
import '../models/library_entry.dart';

class LibraryRepository {
  LibraryRepository(this.store);
  final AppDatabase store;
  Future<List<LibraryEntry>> all(int profile) async =>
      (await (await store.database).rawQuery(
        '''SELECT b.*, l.status, p.fraction, d.relative_path
      FROM libraries l JOIN books b ON b.id=l.book_id
      LEFT JOIN reading_progress p ON p.profile_id=l.profile_id AND p.book_id=l.book_id
      LEFT JOIN downloads d ON d.profile_id=l.profile_id AND d.book_id=l.book_id
      WHERE l.profile_id=? ORDER BY l.added_at DESC''',
        [profile],
      )).map(LibraryEntry.new).toList();
  Future<void> save(int profile, Book book) async {
    await (await store.database).transaction((tx) async {
      // Update in place, never REPLACE: foreign keys and related rows must survive.
      await tx.insert(
        'books',
        book.toRow(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      final values = book.toRow()..remove('id');
      // A partial catalogue response must not erase previously verified data.
      for (final field in [
        'description',
        'epub_url',
        'cover_url',
        'publish_year',
      ]) {
        if (values[field] == null) {
          values.remove(field);
        }
      }
      await tx.update('books', values, where: 'id=?', whereArgs: [book.key]);
      await tx.insert('libraries', {
        'profile_id': profile,
        'book_id': book.key,
        'added_at': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
  }

  Future<void> remove(int profile, String book) async =>
      (await store.database).delete(
        'libraries',
        where: 'profile_id=? AND book_id=?',
        whereArgs: [profile, book],
      );
  Future<void> status(int profile, String book, String status) async {
    if (!readingStatuses.contains(status)) {
      throw ArgumentError('Unknown reading status');
    }
    await (await store.database).update(
      'libraries',
      {
        'status': status,
        'completed_at': status == 'Completed'
            ? DateTime.now().toIso8601String()
            : null,
      },
      where: 'profile_id=? AND book_id=?',
      whereArgs: [profile, book],
    );
  }

  Future<List<Map<String, Object?>>> collections(int profile) async =>
      (await store.database).query(
        'collections',
        where: 'profile_id=?',
        whereArgs: [profile],
        orderBy: 'name',
      );
  Future<void> createCollection(int profile, String name) async {
    if (name.trim().isEmpty || name.trim().length > 80) {
      throw ArgumentError('Collection name must be 1–80 characters.');
    }
    await (await store.database).insert('collections', {
      'profile_id': profile,
      'name': name.trim(),
    });
  }

  Future<void> renameCollection(int profile, int id, String name) async {
    if (name.trim().isEmpty || name.trim().length > 80) {
      throw ArgumentError('Collection name must be 1–80 characters.');
    }
    await (await store.database).update(
      'collections',
      {'name': name.trim()},
      where: 'profile_id=? AND id=?',
      whereArgs: [profile, id],
    );
  }

  Future<void> deleteCollection(int profile, int id) async =>
      (await store.database).delete(
        'collections',
        where: 'profile_id=? AND id=?',
        whereArgs: [profile, id],
      );
  Future<Set<String>> collectionMembers(int profile, int id) async =>
      (await (await store.database).query(
        'collection_books',
        where: 'profile_id=? AND collection_id=?',
        whereArgs: [profile, id],
      )).map((r) => r['book_id'] as String).toSet();
  Future<void> collect(
    int profile,
    int collection,
    String book,
    bool include,
  ) async {
    final db = await store.database;
    if (include) {
      await db.insert('collection_books', {
        'profile_id': profile,
        'collection_id': collection,
        'book_id': book,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await db.delete(
        'collection_books',
        where: 'profile_id=? AND collection_id=? AND book_id=?',
        whereArgs: [profile, collection, book],
      );
    }
  }
}
