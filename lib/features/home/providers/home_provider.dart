import 'package:flutter/foundation.dart';

import '../../books/models/book.dart';
import '../../books/repositories/books_repository.dart';
import '../../library/repositories/library_repository.dart';

class HomeProvider extends ChangeNotifier {
  HomeProvider(this.books, this.library, this.profileId);
  final BooksRepository books;
  final LibraryRepository library;
  final int profileId;
  List<Book> recommendations = [];
  String subject = 'fiction';
  bool loading = true, _disposed = false;
  String? error;
  int _request = 0;
  Future<void> refresh() async {
    final request = ++_request;
    loading = true;
    error = null;
    if (!_disposed) {
      notifyListeners();
    }
    try {
      final saved = await library.all(profileId);
      const genres = [
        'fantasy',
        'mystery',
        'history',
        'science',
        'biography',
        'romance',
      ];
      final subjects = saved
          .take(5)
          .expand((e) => e.book.subjects)
          .join(' ')
          .toLowerCase();
      final topic = genres.where(subjects.contains).firstOrNull ?? 'fiction';
      final page = await books.discover('', category: topic);
      if (_disposed || request != _request) {
        return;
      }
      final ids = saved.map((e) => e.book.key).toSet();
      recommendations = page.books
          .where((b) => !ids.contains(b.key))
          .take(5)
          .toList();
      subject = topic;
    } catch (_) {
      if (_disposed || request != _request) {
        return;
      }
      error = 'Recommendations need an internet connection. Your library is available offline.';
    } finally {
      if (!_disposed && request == _request) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
