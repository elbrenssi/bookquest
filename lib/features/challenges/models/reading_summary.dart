String localDay(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

int readingStreak(Iterable<String> days, DateTime now) {
  final read = days.toSet();
  var cursor = DateTime(now.year, now.month, now.day);
  if (!read.contains(localDay(cursor))) {
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  var streak = 0;
  while (read.contains(localDay(cursor))) {
    streak++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}

class ReadingSummary {
  const ReadingSummary({
    this.seconds = 0,
    this.todaySeconds = 0,
    this.completed = 0,
    this.streak = 0,
    this.xp = 0,
    this.history = const [],
    this.achievements = const [],
    this.challenges = const [],
  });
  final int seconds, todaySeconds, completed, streak, xp;
  final List<Map<String, Object?>> history, achievements, challenges;
  int get level => 1 + xp ~/ 100;
}
