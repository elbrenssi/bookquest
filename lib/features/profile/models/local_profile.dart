class LocalProfile {
  const LocalProfile({
    required this.id,
    required this.name,
    this.savedBookCount = 0,
  });
  final int id;
  final String name;
  final int savedBookCount;
  factory LocalProfile.fromRow(Map<String, Object?> row) => LocalProfile(
    id: row['id'] as int,
    name: row['name'] as String,
    savedBookCount: (row['saved_book_count'] as num?)?.toInt() ?? 0,
  );
}
