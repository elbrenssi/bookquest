import 'dart:convert';

class Book {
  final String key;
  final String title;
  final String author;
  final int? firstPublishYear;
  final int? coverId;
  final String? coverUrl;
  final String? description;
  final String? epubUrl;
  final String source;
  final List<String> subjects;

  const Book({
    required this.key,
    required this.title,
    required this.author,
    this.firstPublishYear,
    this.coverId,
    this.coverUrl,
    this.description,
    this.epubUrl,
    this.source = 'openlibrary',
    this.subjects = const [],
  });
  String? get cover =>
      coverUrl ??
      (coverId == null
          ? null
          : 'https://covers.openlibrary.org/b/id/$coverId-M.jpg');
  bool get hasFreeEpub => source == 'gutenberg' && epubUrl != null;

  factory Book.fromJson(Map<String, dynamic> json) => Book(
    key: json['key'] as String,
    title: (json['title'] as String?) ?? 'Untitled',
    author:
        (json['author_name'] as List?)?.firstOrNull?.toString() ??
        'Unknown author',
    firstPublishYear: (json['first_publish_year'] as num?)?.toInt(),
    coverId: (json['cover_i'] as num?)?.toInt(),
    subjects:
        (json['subject'] as List?)?.take(8).map((s) => s.toString()).toList() ??
        [],
  );
  factory Book.fromGutendex(Map<String, dynamic> json) {
    final formats = json['formats'] as Map<String, dynamic>? ?? {};
    final summaries = json['summaries'] as List?;
    final copyright = json['copyright'];
    return Book(
      key: 'gutenberg:${json['id']}',
      title: json['title'] as String? ?? 'Untitled',
      author:
          (json['authors'] as List?)
              ?.map((a) => a['name'])
              .join(', ')
              .replaceAll(RegExp(r'^$'), 'Unknown author') ??
          'Unknown author',
      coverUrl: formats['image/jpeg'] as String?,
      description: summaries?.firstOrNull?.toString(),
      epubUrl: copyright == false
          ? formats['application/epub+zip'] as String?
          : null,
      source: 'gutenberg',
      subjects:
          (json['subjects'] as List?)?.map((s) => s.toString()).toList() ?? [],
    );
  }
  Map<String, Object?> toRow() => {
    'id': key,
    'title': title,
    'author': author,
    'publish_year': firstPublishYear,
    'cover_url': cover,
    'description': description,
    'epub_url': epubUrl,
    'source': source,
    'subjects': jsonEncode(subjects),
  };
  factory Book.fromRow(Map<String, Object?> row) => Book(
    key: row['id'] as String,
    title: row['title'] as String,
    author: row['author'] as String,
    firstPublishYear: row['publish_year'] as int?,
    coverUrl: row['cover_url'] as String?,
    description: row['description'] as String?,
    epubUrl: row['epub_url'] as String?,
    source: row['source'] as String,
    subjects: (jsonDecode(row['subjects'] as String) as List).cast<String>(),
  );
  Book withDescription(String value) => Book(
    key: key,
    title: title,
    author: author,
    firstPublishYear: firstPublishYear,
    coverId: coverId,
    coverUrl: coverUrl,
    description: value,
    epubUrl: epubUrl,
    source: source,
    subjects: subjects,
  );
}
