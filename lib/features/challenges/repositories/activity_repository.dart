import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/database/app_database.dart';
import '../models/reading_summary.dart';

class ActivityRepository {
  ActivityRepository(this.store);
  final AppDatabase store;

  Future<ReadingSummary> summary(int profile, {int dailyMinutes = 15}) async {
    final db = await store.database;
    final now = DateTime.now();
    final today = localDay(now);
    return db.transaction((tx) async {
      final history = await tx.rawQuery(
        '''SELECT day, SUM(seconds) seconds FROM reading_sessions
        WHERE profile_id=? GROUP BY day ORDER BY day DESC''',
        [profile],
      );
      final total = history.fold<int>(0, (v, r) => v + (r['seconds'] as int));
      final todaySeconds =
          history.where((r) => r['day'] == today).firstOrNull?['seconds']
              as int? ??
          0;
      final completed =
          (await tx.rawQuery(
                "SELECT COUNT(*) n FROM libraries WHERE profile_id=? AND status='Completed'",
                [profile],
              )).first['n']
              as int;
      final streak = readingStreak(history.map((r) => r['day'] as String), now);
      final challenges = await tx.query(
        'challenges',
        where: 'profile_id=?',
        whereArgs: [profile],
        orderBy: 'created_at DESC',
      );
      final evaluated = <Map<String, Object?>>[];
      Future<void> award(String code, String title, int xp) async =>
          tx.insert('achievements', {
            'profile_id': profile,
            'code': code,
            'title': title,
            'xp': xp,
            'earned_at': now.toIso8601String(),
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
      if (completed > 0) {
        await award('first_book', 'First book completed', 50);
      }
      if (total >= 6000) {
        await award('100_minutes', '100 minutes of reading', 100);
      }
      if (streak >= 7) {
        await award('week_streak', 'Seven-day streak', 100);
      }
      if (todaySeconds >= dailyMinutes * 60) {
        await award('daily:$today', 'Daily reading goal · $today', 20);
      }
      for (final goal in challenges) {
        final kind = goal['kind'];
        final since = goal['created_at'];
        final rows = kind == 'books'
            ? await tx.rawQuery(
                "SELECT COUNT(*) n FROM libraries WHERE profile_id=? AND status='Completed' AND completed_at>=?",
                [profile, since],
              )
            : await tx.rawQuery(
                kind == 'days'
                    ? 'SELECT COUNT(DISTINCT day) n FROM reading_sessions WHERE profile_id=? AND started_at>=?'
                    : 'SELECT COALESCE(SUM(seconds),0)/60 n FROM reading_sessions WHERE profile_id=? AND started_at>=?',
                [profile, since],
              );
        final progress = (rows.first['n'] as num).toInt();
        final earned = await tx.query(
          'achievements',
          where: 'profile_id=? AND code=?',
          whereArgs: [profile, 'challenge:${goal['id']}'],
        );
        final done = progress >= (goal['target'] as int) || earned.isNotEmpty;
        evaluated.add({...goal, 'progress': progress, 'done': done});
        if (done) {
          await award('challenge:${goal['id']}', goal['title'] as String, 100);
        }
      }
      final awards = await tx.query(
        'achievements',
        where: 'profile_id=?',
        whereArgs: [profile],
        orderBy: 'earned_at DESC',
      );
      return ReadingSummary(
        seconds: total,
        todaySeconds: todaySeconds,
        completed: completed,
        streak: streak,
        xp: awards.fold<int>(0, (v, r) => v + (r['xp'] as int)),
        history: history,
        achievements: awards,
        challenges: evaluated,
      );
    });
  }

  Future<void> createGoal(
    int profile,
    String title,
    String kind,
    int target,
  ) async {
    _validate(title, kind, target);
    await (await store.database).insert('challenges', {
      'profile_id': profile,
      'title': title.trim(),
      'kind': kind,
      'target': target,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> editGoal(
    int profile,
    int id,
    String title,
    String kind,
    int target,
  ) async {
    _validate(title, kind, target);
    final db = await store.database;
    await db.transaction((tx) async {
      final earned = await tx.query(
        'achievements',
        where: 'profile_id=? AND code=?',
        whereArgs: [profile, 'challenge:$id'],
      );
      if (earned.isNotEmpty) {
        throw StateError(
          'Completed goals cannot be edited. Create a new goal.',
        );
      }
      await tx.update(
        'challenges',
        {'title': title.trim(), 'kind': kind, 'target': target},
        where: 'profile_id=? AND id=?',
        whereArgs: [profile, id],
      );
    });
  }

  Future<void> deleteGoal(int profile, int id) async =>
      (await store.database).delete(
        'challenges',
        where: 'profile_id=? AND id=?',
        whereArgs: [profile, id],
      );
  void _validate(String title, String kind, int target) {
    if (title.trim().isEmpty ||
        title.trim().length > 100 ||
        !['books', 'minutes', 'days'].contains(kind) ||
        target < 1 ||
        target > 100000) {
      throw ArgumentError('Enter a title and a target between 1 and 100000.');
    }
  }
}
