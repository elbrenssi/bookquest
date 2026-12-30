import '../../../core/database/app_database.dart';

import 'package:sqflite_common/sqlite_api.dart';

import '../models/local_profile.dart';

class ProfileRepository {
  ProfileRepository(this.store);
  final AppDatabase store;
  Future<List<LocalProfile>> all() async =>
      (await (await store.database).rawQuery(
        'SELECT p.*, COUNT(l.book_id) saved_book_count FROM profiles p '
        'LEFT JOIN libraries l ON l.profile_id=p.id '
        'GROUP BY p.id ORDER BY p.created_at,p.id',
      )).map(LocalProfile.fromRow).toList();
  Future<int?> activeId() async =>
      (await (await store.database).query('app_state'))
              .first['active_profile_id']
          as int?;
  Future<int> create(String name) async {
    final clean = _name(name);
    return (await store.database).transaction((tx) async {
      await _checkName(tx, clean);
      final id = await tx.insert('profiles', {
        'name': clean,
        'created_at': DateTime.now().toIso8601String(),
      });
      await tx.update('app_state', {'active_profile_id': id}, where: 'id = 1');
      return id;
    });
  }

  Future<void> select(int? id) async {
    final db = await store.database;
    await db.update('app_state', {'active_profile_id': id}, where: 'id = 1');
  }

  Future<void> rename(int id, String name) async {
    final clean = _name(name);
    await (await store.database).transaction((tx) async {
      await _checkName(tx, clean, exceptId: id);
      await tx.update(
        'profiles',
        {'name': clean},
        where: 'id=?',
        whereArgs: [id],
      );
    });
  }

  Future<void> _checkName(
    DatabaseExecutor tx,
    String name, {
    int? exceptId,
  }) async {
    final rows = await tx.query('profiles', columns: ['id', 'name']);
    final duplicate = rows.any(
      (row) =>
          row['id'] != exceptId &&
          (row['name'] as String).trim().toLowerCase() == name.toLowerCase(),
    );
    if (duplicate) {
      throw ArgumentError(
        'A saved profile already uses this name. Choose Open saved profile to continue with its library.',
      );
    }
  }

  Future<void> delete(int id) async => (await store.database).delete(
    'profiles',
    where: 'id = ?',
    whereArgs: [id],
  );
  Future<Map<String, String>> settings(int id) async => {
    for (final row in await (await store.database).query(
      'settings',
      where: 'profile_id = ?',
      whereArgs: [id],
    ))
      row['key'] as String: row['value'] as String,
  };
  Future<void> setSetting(int id, String key, String value) async {
    await (await store.database).transaction((tx) async {
      final updated = await tx.update(
        'settings',
        {'value': value},
        where: 'profile_id=? AND key=?',
        whereArgs: [id, key],
      );
      if (updated == 0) {
        await tx.insert('settings', {
          'profile_id': id,
          'key': key,
          'value': value,
        });
      }
    });
  }

  String _name(String value) {
    final name = value.trim();
    if (name.isEmpty || name.length > 60) {
      throw ArgumentError('Enter a name between 1 and 60 characters.');
    }
    return name;
  }
}
