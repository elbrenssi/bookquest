import 'package:flutter/foundation.dart';

import '../../books/models/book.dart';
import '../models/library_entry.dart';
import '../repositories/library_repository.dart';

class LibraryProvider extends ChangeNotifier {
  LibraryProvider(this.repository, this.profileId);
  final LibraryRepository repository;
  final int profileId;
  List<LibraryEntry> entries = [];
  bool loading = true;
  String? error;
  bool _disposed = false;
  Future<void> refresh() async {
    try {
      entries = await repository.all(profileId);
      error = null;
    } catch (_) {
      error = 'Could not load your library. Check device storage and retry.';
    }
    loading = false;
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> save(Book book) async {
    await repository.save(profileId, book);
    await refresh();
  }

  Future<void> remove(String book) async {
    await repository.remove(profileId, book);
    await refresh();
  }

  Future<void> setStatus(String book, String status) async {
    await repository.status(profileId, book, status);
    await refresh();
  }

  LibraryEntry? entry(String id) =>
      entries.where((e) => e.book.key == id).firstOrNull;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
