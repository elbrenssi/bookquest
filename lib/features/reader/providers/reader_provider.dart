import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../books/models/book.dart';
import '../models/epub_document.dart';
import '../repositories/reader_repository.dart';
import '../services/ebook_storage.dart';

class ReaderProvider extends ChangeNotifier {
  ReaderProvider(this.repository, this.storage, this.profileId, this.book);
  final ReaderRepository repository;
  final EbookStorage storage;
  final int profileId;
  final Book book;
  EpubDocument? document;
  int chapter = 0, paragraph = 0;
  String? error;
  bool loading = true, _disposed = false, _completed = false;
  List<Map<String, Object?>> bookmarks = [];
  final Stopwatch _watch = Stopwatch();
  int _credited = 0;
  Timer? _timer;
  Future<void> _writes = Future.value();
  String get text => document!.chapters[chapter].paragraphs[paragraph];
  double get fraction => document!.fraction(chapter, paragraph);
  bool get last =>
      document != null &&
      chapter == document!.chapters.length - 1 &&
      paragraph == document!.chapters[chapter].paragraphs.length - 1;
  Future<void> open() async {
    loading = true;
    error = null;
    _notify();
    try {
      document = await storage.open(profileId, book);
      final saved = await repository.progress(profileId, book.key);
      _completed = (saved?['fraction'] as num? ?? 0) >= 1;
      chapter = (saved?['chapter'] as int? ?? 0).clamp(
        0,
        document!.chapters.length - 1,
      );
      paragraph = (saved?['paragraph'] as int? ?? 0).clamp(
        0,
        document!.chapters[chapter].paragraphs.length - 1,
      );
      bookmarks = await repository.bookmarks(profileId, book.key);
      if (!_disposed) {
        _watch.start();
        _timer?.cancel();
        _timer = Timer.periodic(
          const Duration(seconds: 15),
          (_) => unawaited(checkpoint()),
        );
        await checkpoint();
      }
    } catch (e) {
      error = e is FormatException
          ? e.message
          : e is StateError
          ? e.message
          : 'Could not open this ebook. Retry or download it again.';
    }
    loading = false;
    _notify();
  }

  Future<void> checkpoint({bool completed = false}) {
    if (document == null) {
      return Future.value();
    }
    final elapsed = _watch.elapsed.inSeconds;
    final seconds = elapsed - _credited;
    _credited = elapsed;
    if (completed) {
      _completed = true;
    }
    final c = chapter, p = paragraph, f = _completed ? 1.0 : fraction;
    final start = DateTime.now().subtract(Duration(seconds: seconds));
    // Serialize writes so rapid navigation cannot overwrite a newer position.
    _writes = _writes.then((_) async {
      try {
        await repository.checkpoint(
          profileId,
          book.key,
          c,
          p,
          f,
          seconds: seconds,
          started: start,
          completed: _completed,
        );
        if (error != null) {
          error = null;
          _notify();
        }
      } catch (_) {
        _credited -= seconds;
        error =
            'Could not save reading progress. Check device storage and retry.';
        _notify();
      }
    });
    return _writes;
  }

  Future<void> complete() async {
    await checkpoint(completed: true);
    if (error != null) {
      throw StateError(error!);
    }
  }

  Future<void> move(int direction) async {
    if (document == null) {
      return;
    }
    if (direction > 0) {
      if (last) {
        return;
      }
      if (paragraph + 1 < document!.chapters[chapter].paragraphs.length) {
        paragraph++;
      } else {
        chapter++;
        paragraph = 0;
      }
    } else if (paragraph > 0) {
      paragraph--;
    } else if (chapter > 0) {
      chapter--;
      paragraph = document!.chapters[chapter].paragraphs.length - 1;
    }
    _notify();
    await checkpoint();
  }

  Future<void> jump(int c, int p) async {
    chapter = c.clamp(0, document!.chapters.length - 1);
    paragraph = p.clamp(0, document!.chapters[chapter].paragraphs.length - 1);
    _notify();
    await checkpoint();
  }

  Future<void> toggleBookmark() async {
    final existing = bookmarks
        .where((b) => b['chapter'] == chapter && b['paragraph'] == paragraph)
        .firstOrNull;
    if (existing == null) {
      await repository.addBookmark(
        profileId,
        book.key,
        chapter,
        paragraph,
        text.substring(0, text.length.clamp(0, 90)),
      );
    } else {
      await repository.deleteBookmark(profileId, existing['id'] as int);
    }
    bookmarks = await repository.bookmarks(profileId, book.key);
    _notify();
  }

  void pause() {
    _watch.stop();
    unawaited(checkpoint());
  }

  void resume() {
    if (document != null && !_disposed) {
      _watch.start();
    }
  }

  Future<void> finishSession() async {
    _timer?.cancel();
    _watch.stop();
    await checkpoint();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _watch.stop();
    unawaited(checkpoint());
    super.dispose();
  }
}
