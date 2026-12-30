import 'package:flutter/foundation.dart';

import '../models/book.dart';
import '../../../core/api/catalogue_exception.dart';
import '../repositories/books_repository.dart';

class BooksProvider extends ChangeNotifier {
  BooksProvider(this.repository);
  final BooksRepository repository;
  List<Book> books = [];
  bool isLoading = false,
      hasMore = false,
      freeOnly = false,
      hasSearched = false;
  String? error, category, notice;
  String query = '';
  int _page = 0, _request = 0;
  bool _disposed = false;
  Future<void> searchBooks(String value) async {
    query = value;
    await load(reset: true);
  }

  Future<void> filter({bool? free, String? subject}) async {
    if (free != null) {
      freeOnly = free;
    }
    category = subject;
    await load(reset: true);
  }

  Future<void> load({bool reset = false}) async {
    if (isLoading && !reset) {
      return;
    }
    final request = ++_request;
    final next = reset ? 1 : _page + 1;
    if (reset) {
      books = [];
    }
    isLoading = true;
    hasSearched = true;
    error = null;
    notice = null;
    notifyListeners();
    try {
      final result = await repository.discover(
        query,
        page: next,
        category: category,
        free: freeOnly,
      );
      if (request != _request || _disposed) {
        return;
      }
      if (result.page == 1 && next > 1) {
        books = [];
      }
      final byId = {
        for (final b in [...books, ...result.books]) b.key: b,
      };
      books = byId.values.toList();
      hasMore = result.hasMore;
      notice = result.notice;
      _page = result.page ?? next;
    } catch (failure) {
      if (request != _request || _disposed) {
        return;
      }
      error = failure is CatalogueException ? failure.message : 'The catalogue data could not be loaded. Please retry. Saved books are available in your library.';
    } finally {
      if (request == _request && !_disposed) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    repository.apiService.close();
    super.dispose();
  }
}
