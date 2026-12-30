import '../models/book.dart';
import '../../../core/api/catalogue_exception.dart';
import '../services/books_api_service.dart';

class BookPage {
  const BookPage(this.books, this.hasMore, {this.notice, this.page});
  final int? page;
  final String? notice;
  final List<Book> books;
  final bool hasMore;
}

class BooksRepository {
  final BooksApiService apiService;
  BooksRepository(this.apiService);
  bool _useGutenberg = false;
  Future<List<Book>> searchBooks(
    String query, {
    int page = 1,
    String? category,
  }) async {
    final rows = await apiService.searchBooks(
      query,
      page: page,
      category: category,
    );
    return rows
        .whereType<Map<String, dynamic>>()
        .where((r) => r['key'] is String)
        .map(Book.fromJson)
        .toList();
  }

  Future<BookPage> discover(
    String query, {
    int page = 1,
    String? category,
    bool free = false,
  }) async {
    if (free) {
      var fallbackPage = page;
      if (!_useGutenberg) {
        try {
          final data = await apiService.freeBooks(
            query,
            page: page,
            category: category,
          );
          return BookPage(
            (data['results'] as List? ?? [])
                .cast<Map<String, dynamic>>()
                .where((row) => row['id'] is num)
                .map(Book.fromGutendex)
                .where((book) => book.hasFreeEpub)
                .toList(),
            data['next'] != null,
          );
        } on CatalogueException {
          _useGutenberg = true;
          fallbackPage = 1; // A different catalogue has a different page order.
        }
      }
      final fallback = await apiService.gutenberg.search(
        query,
        page: fallbackPage,
        category: category,
      );
      return BookPage(
        fallback.books,
        fallback.hasMore,
        page: fallbackPage,
        notice: 'Showing results directly from Project Gutenberg. Open a book to check its free EPUB editions.',
      );
    }

    final books = await searchBooks(query, page: page, category: category);
    return BookPage(books, books.length == BooksApiService.pageSize);
  }

  Future<Book> details(Book book) async {
    if (book.source == 'gutenberg' && !book.hasFreeEpub) {
      return apiService.gutenberg.details(book);
    }
    return book.description != null || book.source != 'openlibrary'
        ? book
        : book.withDescription(await apiService.description(book.key));
  }
}
