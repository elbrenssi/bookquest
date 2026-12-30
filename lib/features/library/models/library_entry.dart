import '../../books/models/book.dart';

const readingStatuses = ['Want to Read', 'Reading', 'Completed'];

class LibraryEntry {
  LibraryEntry(Map<String, Object?> row)
    : book = Book.fromRow(row),
      status = row['status'] as String,
      fraction = (row['fraction'] as num?)?.toDouble() ?? 0,
      downloaded = row['relative_path'] != null;
  final Book book;
  final String status;
  final double fraction;
  final bool downloaded;
}
