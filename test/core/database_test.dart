import 'dart:io';

import 'package:test/test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bookquest/core/database/app_database.dart';
import 'package:bookquest/features/profile/repositories/profile_repository.dart';
import 'package:bookquest/features/library/repositories/library_repository.dart';
import 'package:bookquest/features/books/models/book.dart';
import 'package:bookquest/features/reader/repositories/reader_repository.dart';
import 'package:bookquest/features/challenges/repositories/activity_repository.dart';
import 'package:bookquest/features/challenges/models/reading_summary.dart';

void main() {
  sqfliteFfiInit();
  late AppDatabase store;
  late ProfileRepository profiles;
  late LibraryRepository library;
  late ReaderRepository reader;
  late int alice, bob;
  const book = Book(key: '/works/OL1W', title: 'Test book', author: 'Author');
  setUp(() async {
    store = AppDatabase(databaseFactoryFfi, inMemoryDatabasePath);
    profiles = ProfileRepository(store);
    library = LibraryRepository(store);
    reader = ReaderRepository(store);
    alice = await profiles.create('Alice');
    bob = await profiles.create('Bob');
  });
  tearDown(() async => store.close());

  test(
    'registration, active session, rename, logout and deletion are real CRUD',
    () async {
      expect(await profiles.activeId(), bob);
      await profiles.select(alice);
      await profiles.rename(alice, 'Alice edited');
      expect((await profiles.all()).first.name, 'Alice edited');
      expect(await profiles.activeId(), alice);
      await profiles.select(null);
      expect(await profiles.activeId(), isNull);
      await profiles.delete(bob);
      expect((await profiles.all()).length, 1);
      await expectLater(profiles.create(' '), throwsArgumentError);
    },
  );
  test('invalid active profile is rejected by foreign keys', () async {
    await expectLater(profiles.select(999), throwsA(isA<DatabaseException>()));
  });
  test('stable IDs prevent duplicates and preserve status, progress, and bookmarks', () async {
    await library.save(alice, book);
    await library.status(alice, book.key, 'Reading');
    await reader.checkpoint(alice, book.key, 2, 3, .5, seconds: 65);
    await reader.addBookmark(alice, book.key, 2, 3, 'A passage');
    await library.save(alice, book);
    await library.save(bob, book);
    expect((await library.all(alice)).length, 1);
    expect((await library.all(alice)).single.status, 'Reading');
    expect((await library.all(alice)).single.fraction, .5);
    expect((await reader.bookmarks(alice, book.key)).length, 1);
    expect((await library.all(bob)).single.fraction, 0);
    expect(await reader.bookmarks(bob, book.key), isEmpty);
  });
  test('partial catalogue data preserves a saved EPUB and download', () async {
    const complete = Book(
      key: 'gutenberg:11',
      title: 'Alice',
      author: 'Carroll',
      source: 'gutenberg',
      epubUrl: 'https://www.gutenberg.org/11.epub',
    );
    const partial = Book(
      key: 'gutenberg:11',
      title: 'Alice',
      author: 'Carroll',
      source: 'gutenberg',
    );
    await library.save(alice, complete);
    await reader.saveDownload(alice, complete.key, '$alice/11.epub', 123);
    await library.save(alice, partial);
    final entry = (await library.all(alice)).single;
    expect(entry.book.epubUrl, complete.epubUrl);
    expect(entry.downloaded, isTrue);
    expect(await reader.download(alice, complete.key), isNotNull);
  });
  test('library statuses and collection CRUD are profile scoped', () async {
    await library.save(alice, book);
    await library.save(bob, book);
    await library.status(alice, book.key, 'Completed');
    expect((await library.all(bob)).single.status, 'Want to Read');
    await library.createCollection(alice, 'Favourites');
    final id = (await library.collections(alice)).single['id'] as int;
    await library.collect(alice, id, book.key, true);
    expect(await library.collectionMembers(alice, id), {book.key});
    await expectLater(
      library.collect(bob, id, book.key, true),
      throwsA(isA<DatabaseException>()),
    );
    await library.renameCollection(alice, id, 'Keepers');
    expect((await library.collections(alice)).single['name'], 'Keepers');
    await library.collect(alice, id, book.key, false);
    expect(await library.collectionMembers(alice, id), isEmpty);
    await library.deleteCollection(alice, id);
    expect(await library.collections(alice), isEmpty);
  });
  test('bookmarks and downloads are isolated and deletable', () async {
    await library.save(alice, book);
    await library.save(bob, book);
    await reader.addBookmark(alice, book.key, 0, 0, 'start');
    await reader.addBookmark(alice, book.key, 0, 0, 'duplicate');
    final mark = (await reader.bookmarks(alice, book.key)).single;
    await reader.deleteBookmark(bob, mark['id'] as int);
    expect((await reader.bookmarks(alice, book.key)).length, 1);
    await reader.deleteBookmark(alice, mark['id'] as int);
    expect(await reader.bookmarks(alice, book.key), isEmpty);
    await reader.saveDownload(alice, book.key, '$alice/1.epub', 123);
    expect(await reader.download(bob, book.key), isNull);
    await reader.deleteDownload(bob, book.key);
    expect(await reader.download(alice, book.key), isNotNull);
    await reader.deleteDownload(alice, book.key);
    expect(await reader.download(alice, book.key), isNull);
  });
  test('settings belong to a profile and upsert without duplicates', () async {
    await profiles.setSetting(alice, 'theme', 'dark');
    await profiles.setSetting(alice, 'theme', 'light');
    expect(await profiles.settings(alice), {'theme': 'light'});
    expect(await profiles.settings(bob), isEmpty);
  });
  test(
    'sessions, achievements, goal rewards are real and idempotent',
    () async {
      final activity = ActivityRepository(store);
      await library.save(alice, book);
      await activity.createGoal(alice, 'Read a little', 'minutes', 1);
      await reader.checkpoint(
        alice,
        book.key,
        0,
        1,
        .3,
        seconds: 900,
        started: DateTime.now(),
        completed: true,
      );
      final first = await activity.summary(alice);
      final second = await activity.summary(alice);
      expect(first.seconds, 900);
      expect(first.completed, 1);
      expect(first.streak, 1);
      expect(first.challenges.single['done'], true);
      expect(first.xp, 170);
      expect(second.xp, first.xp);
      expect((await activity.summary(bob)).xp, 0);
      final goal = first.challenges.single['id'] as int;
      await expectLater(
        activity.editGoal(alice, goal, 'Change', 'books', 2),
        throwsStateError,
      );
      await activity.deleteGoal(alice, goal);
      expect((await activity.summary(alice)).xp, 170);
    },
  );
  test('goal create, edit, delete and validation', () async {
    final activity = ActivityRepository(store);
    await activity.createGoal(alice, 'Read three', 'books', 3);
    final id = (await activity.summary(alice)).challenges.single['id'] as int;
    await activity.editGoal(alice, id, 'Read two', 'books', 2);
    expect((await activity.summary(alice)).challenges.single['target'], 2);
    await activity.deleteGoal(bob, id);
    expect((await activity.summary(alice)).challenges.length, 1);
    await activity.deleteGoal(alice, id);
    expect((await activity.summary(alice)).challenges, isEmpty);
    await expectLater(
      activity.createGoal(alice, '', 'books', 0),
      throwsArgumentError,
    );
  });
  test('sessions crossing midnight are split into local days', () async {
    await library.save(alice, book);
    await reader.checkpoint(
      alice,
      book.key,
      0,
      0,
      0,
      seconds: 120,
      started: DateTime(2025, 2, 1, 23, 59),
    );
    final history = (await ActivityRepository(store).summary(alice)).history;
    expect(history.map((r) => r['seconds']), [60, 60]);
    expect(history.map((r) => r['day']), ['2025-02-02', '2025-02-01']);
  });
  test(
    'deleting a library cascades its activity but keeps other profiles',
    () async {
      for (final id in [alice, bob]) {
        await library.save(id, book);
        await reader.checkpoint(id, book.key, 0, 0, .1, seconds: 10);
        await reader.addBookmark(id, book.key, 0, 0, 'start');
      }
      await library.remove(alice, book.key);
      expect(await reader.progress(alice, book.key), isNull);
      expect(await reader.bookmarks(alice, book.key), isEmpty);
      expect((await ActivityRepository(store).summary(alice)).seconds, 0);
      expect((await ActivityRepository(store).summary(bob)).seconds, 10);
    },
  );
  test(
    'deleting a profile cascades all owned data and clears session',
    () async {
      await library.save(alice, book);
      await library.save(bob, book);
      await profiles.setSetting(alice, 'theme', 'dark');
      await profiles.select(alice);
      await profiles.delete(alice);
      expect(await profiles.activeId(), isNull);
      expect(await library.all(alice), isEmpty);
      expect(await profiles.settings(alice), isEmpty);
      expect((await library.all(bob)).length, 1);
    },
  );
  test(
    'streak handles yesterday, missed days, month boundaries and DST dates',
    () {
      expect(
        readingStreak(['2025-03-30', '2025-03-31'], DateTime(2025, 4, 1)),
        2,
      );
      expect(readingStreak(['2025-03-29'], DateTime(2025, 4, 1)), 0);
      expect(readingStreak(['2025-04-01'], DateTime(2025, 4, 1)), 1);
    },
  );

  test('normal app restarts retain selected profile, personal data and explicit logout', () async {
    final directory = await Directory.systemTemp.createTemp(
      'bookquest_restart_',
    );
    final file = '${directory.path}/bookquest.db';
    AppDatabase? disk;
    try {
      disk = AppDatabase(databaseFactoryFfi, file);
      final repository = ProfileRepository(disk);
      final selected = await repository.create('Keep this profile');
      await repository.create('Second profile');
      await repository.select(selected);
      await repository.setSetting(selected, 'theme', 'dark');
      await LibraryRepository(disk).save(selected, book);
      await ReaderRepository(disk)
          .checkpoint(selected, book.key, 2, 3, .5, seconds: 45);
      await ReaderRepository(disk)
          .addBookmark(selected, book.key, 2, 3, 'Saved passage');
      await ActivityRepository(disk)
          .createGoal(selected, 'Keep this goal', 'books', 4);
      for (var restart = 0; restart < 3; restart++) {
        await disk!.close();
        disk = AppDatabase(databaseFactoryFfi, file);
        final restored = ProfileRepository(disk);
        expect(await restored.activeId(), selected);
        expect((await restored.all()).length, 2);
        expect(await restored.settings(selected), {'theme': 'dark'});
        expect(
          (await LibraryRepository(disk).all(selected)).single.fraction,
          .5,
        );
        expect(
          (await ReaderRepository(
            disk,
          ).bookmarks(selected, book.key)).single['label'],
          'Saved passage',
        );
        expect((await ActivityRepository(disk).summary(selected)).seconds, 45);
        expect(
          (await ActivityRepository(disk).summary(selected))
              .challenges
              .single['title'],
          'Keep this goal',
        );
      }
      await ProfileRepository(disk!).select(null);
      await disk.close();
      disk = AppDatabase(databaseFactoryFfi, file);
      expect(await ProfileRepository(disk).activeId(), isNull);
      expect((await ProfileRepository(disk).all()).length, 2);
      expect((await LibraryRepository(disk).all(selected)).length, 1);
    } finally {
      await disk?.close();
      await directory.delete(recursive: true);
    }
  });

  test('duplicate profile names cannot create an empty replacement or change the session', () async {
    await library.save(alice, book);
    await profiles.select(alice);
    await expectLater(profiles.create(' alice '), throwsArgumentError);
    expect((await profiles.all()).length, 2);
    expect(await profiles.activeId(), alice);
    expect((await library.all(alice)).single.book.key, book.key);
    await expectLater(profiles.rename(bob, 'ALICE'), throwsArgumentError);
    await profiles.rename(alice, 'ALICE');
    expect((await profiles.all()).first.name, 'ALICE');
  });
  test('legacy duplicate profiles remain selectable with their original isolated libraries', () async {
    final db = await store.database;
    final older = alice;
    final newer = await db.insert('profiles', {
      'name': 'Alice',
      'created_at': DateTime.now().toIso8601String(),
    });
    await library.save(older, book);
    final sameName = (await profiles.all())
        .where((p) => p.name == 'Alice')
        .toList();
    expect(sameName.length, 2);
    expect(sameName.singleWhere((p) => p.id == older).savedBookCount, 1);
    expect(sameName.singleWhere((p) => p.id == newer).savedBookCount, 0);
    await profiles.select(newer);
    expect(await library.all(newer), isEmpty);
    await profiles.select(older);
    expect((await library.all(older)).single.book.key, book.key);
  });

  test('a failed migration rolls back schema changes and retains existing user data', () async {
    final directory = await Directory.systemTemp.createTemp(
      'bookquest_rollback_',
    );
    final file = '${directory.path}/bookquest.db';
    final upgrading = AppDatabase(databaseFactoryFfi, file);
    try {
      final old = await databaseFactoryFfi.openDatabase(
        file,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, v) => AppDatabase.migrate(db, 0, 1),
        ),
      );
      await old.insert('profiles', {
        'id': 99,
        'name': 'Keep me',
        'created_at': '2025-01-01',
      });
      await old.execute('CREATE INDEX session_day ON reading_sessions(day)');
      await old.close();
      await expectLater(upgrading.database, throwsA(isA<DatabaseException>()));
      final preserved = await databaseFactoryFfi.openDatabase(
        file,
        options: OpenDatabaseOptions(version: 1),
      );
      expect((await preserved.query('profiles')).single['name'], 'Keep me');
      expect(await preserved.getVersion(), 1);
      final partial = await preserved.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='index' AND name='library_status'",
      );
      expect(partial, isEmpty);
      await preserved.execute('DROP INDEX session_day');
      await preserved.close();
      expect((await ProfileRepository(upgrading).all()).single.name, 'Keep me');
    } finally {
      await upgrading.close();
      await directory.delete(recursive: true);
    }
  });

  test(
    'version 1 upgrades to version 2 without losing user data, then reopens',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'bookquest_migration_',
      );
      final file = '${directory.path}/bookquest.db';
      try {
        final old = await databaseFactoryFfi.openDatabase(
          file,
          options: OpenDatabaseOptions(
            version: 1,
            onConfigure: (db) => db.execute('PRAGMA foreign_keys=ON'),
            onCreate: (db, v) => AppDatabase.migrate(db, 0, 1),
          ),
        );
        await old.insert('profiles', {
          'id': 42,
          'name': 'Existing reader',
          'created_at': '2025-01-01',
        });
        await old.update('app_state', {'active_profile_id': 42});
        await old.close();
        final upgraded = AppDatabase(databaseFactoryFfi, file);
        final repo = ProfileRepository(upgraded);
        expect((await repo.all()).single.name, 'Existing reader');
        expect(await repo.activeId(), 42);
        await LibraryRepository(upgraded).save(42, book);
        await ReaderRepository(upgraded)
            .checkpoint(42, book.key, 0, 1, .7, seconds: 7);
        final indexes = await (await upgraded.database).rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index' AND name='session_day'",
        );
        expect(indexes.length, 1);
        await upgraded.close();
        final reopened = AppDatabase(databaseFactoryFfi, file);
        expect(await ProfileRepository(reopened).activeId(), 42);
        expect((await LibraryRepository(reopened).all(42)).single.fraction, .7);
        await reopened.close();
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );
}
