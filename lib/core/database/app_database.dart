import 'package:sqflite_common/sqlite_api.dart';

/// One connection per app. SQLite's upgrade callbacks run transactionally.
/// Failed upgrades propagate; we never delete or recreate a user's database.
class AppDatabase {
  AppDatabase(this.factory, this.path);
  final DatabaseFactory factory;
  final String path;
  static const version = 2;
  Database? _database;
  Future<Database>? _opening;

  Future<Database> get database async =>
      _database ??= await (_opening ??= _open());

  Future<Database> _open() async {
    try {
      return await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: version,
          onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, target) => migrate(db, 0, target),
          onUpgrade: migrate,
          onDowngrade: (db, old, target) async => throw StateError(
            'This database needs a newer version of BookQuest. Your data was kept.',
          ),
        ),
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  static Future<void> migrate(Database db, int from, int to) async {
    if (from < 1 && to >= 1) {
      for (final sql in schemaV1) {
        await db.execute(sql);
      }
    }
    if (from < 2 && to >= 2) {
      for (final sql in indexesV2) {
        await db.execute(sql);
      }
    }
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
    _opening = null;
  }

  static const schemaV1 = [
    '''CREATE TABLE profiles (
      id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL CHECK(length(trim(name)) > 0),
      created_at TEXT NOT NULL)''',
    '''CREATE TABLE app_state (
      id INTEGER PRIMARY KEY CHECK(id = 1),
      active_profile_id INTEGER REFERENCES profiles(id) ON DELETE SET NULL)''',
    'INSERT INTO app_state(id) VALUES(1)',
    '''CREATE TABLE books (
      id TEXT PRIMARY KEY, title TEXT NOT NULL, author TEXT NOT NULL,
      publish_year INTEGER, cover_url TEXT, description TEXT, epub_url TEXT,
      source TEXT NOT NULL, subjects TEXT NOT NULL DEFAULT '[]')''',
    '''CREATE TABLE libraries (
      profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
      book_id TEXT NOT NULL REFERENCES books(id),
      status TEXT NOT NULL DEFAULT 'Want to Read'
        CHECK(status IN ('Want to Read','Reading','Completed')),
      added_at TEXT NOT NULL, completed_at TEXT,
      PRIMARY KEY(profile_id, book_id))''',
    '''CREATE TABLE collections (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
      name TEXT NOT NULL CHECK(length(trim(name)) > 0),
      UNIQUE(profile_id, name), UNIQUE(profile_id, id))''',
    '''CREATE TABLE collection_books (
      profile_id INTEGER NOT NULL, collection_id INTEGER NOT NULL, book_id TEXT NOT NULL,
      PRIMARY KEY(profile_id,collection_id,book_id),
      FOREIGN KEY(profile_id,collection_id) REFERENCES collections(profile_id,id) ON DELETE CASCADE,
      FOREIGN KEY(profile_id,book_id) REFERENCES libraries(profile_id,book_id) ON DELETE CASCADE)''',
    '''CREATE TABLE reading_progress (
      profile_id INTEGER NOT NULL, book_id TEXT NOT NULL,
      chapter INTEGER NOT NULL DEFAULT 0 CHECK(chapter >= 0),
      paragraph INTEGER NOT NULL DEFAULT 0 CHECK(paragraph >= 0),
      fraction REAL NOT NULL DEFAULT 0 CHECK(fraction >= 0 AND fraction <= 1),
      updated_at TEXT NOT NULL, PRIMARY KEY(profile_id,book_id),
      FOREIGN KEY(profile_id,book_id) REFERENCES libraries(profile_id,book_id) ON DELETE CASCADE)''',
    '''CREATE TABLE bookmarks (
      id INTEGER PRIMARY KEY AUTOINCREMENT, profile_id INTEGER NOT NULL,
      book_id TEXT NOT NULL, chapter INTEGER NOT NULL, paragraph INTEGER NOT NULL,
      label TEXT NOT NULL, created_at TEXT NOT NULL,
      UNIQUE(profile_id,book_id,chapter,paragraph),
      FOREIGN KEY(profile_id,book_id) REFERENCES libraries(profile_id,book_id) ON DELETE CASCADE)''',
    '''CREATE TABLE downloads (
      profile_id INTEGER NOT NULL, book_id TEXT NOT NULL,
      relative_path TEXT NOT NULL, bytes INTEGER NOT NULL, downloaded_at TEXT NOT NULL,
      PRIMARY KEY(profile_id,book_id),
      FOREIGN KEY(profile_id,book_id) REFERENCES libraries(profile_id,book_id) ON DELETE CASCADE)''',
    '''CREATE TABLE reading_sessions (
      id INTEGER PRIMARY KEY AUTOINCREMENT, profile_id INTEGER NOT NULL,
      book_id TEXT NOT NULL, started_at TEXT NOT NULL, day TEXT NOT NULL,
      seconds INTEGER NOT NULL CHECK(seconds > 0),
      FOREIGN KEY(profile_id,book_id) REFERENCES libraries(profile_id,book_id) ON DELETE CASCADE)''',
    '''CREATE TABLE challenges (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
      title TEXT NOT NULL, kind TEXT NOT NULL CHECK(kind IN ('books','minutes','days')),
      target INTEGER NOT NULL CHECK(target > 0), created_at TEXT NOT NULL)''',
    '''CREATE TABLE achievements (
      profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
      code TEXT NOT NULL, title TEXT NOT NULL, xp INTEGER NOT NULL,
      earned_at TEXT NOT NULL, PRIMARY KEY(profile_id,code))''',
    '''CREATE TABLE settings (
      profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
      key TEXT NOT NULL, value TEXT NOT NULL, PRIMARY KEY(profile_id,key))''',
  ];
  static const indexesV2 = [
    'CREATE INDEX library_status ON libraries(profile_id,status)',
    'CREATE INDEX session_day ON reading_sessions(profile_id,day)',
    'CREATE INDEX session_book ON reading_sessions(profile_id,book_id)',
    'CREATE INDEX progress_recent ON reading_progress(profile_id,updated_at)',
    'CREATE INDEX bookmarks_book ON bookmarks(profile_id,book_id)',
  ];
}
