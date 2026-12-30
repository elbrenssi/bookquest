import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:bookquest/core/database/app_database.dart';
import 'package:bookquest/features/books/models/book.dart';
import 'package:bookquest/features/books/providers/books_provider.dart';
import 'package:bookquest/features/books/repositories/books_repository.dart';
import 'package:bookquest/features/books/screens/book_details_screen.dart';
import 'package:bookquest/features/books/services/books_api_service.dart';
import 'package:bookquest/features/challenges/providers/activity_provider.dart';
import 'package:bookquest/features/challenges/repositories/activity_repository.dart';
import 'package:bookquest/features/library/providers/library_provider.dart';
import 'package:bookquest/features/library/repositories/library_repository.dart';
import 'package:bookquest/features/profile/repositories/profile_repository.dart';
import 'package:bookquest/features/reader/repositories/reader_repository.dart';
import 'package:bookquest/features/reader/services/ebook_storage.dart';

class _OfflineBooksRepository extends BooksRepository {
  _OfflineBooksRepository() : super(BooksApiService());
  @override
  Future<Book> details(Book book) async => book;
}

void main() {
  testWidgets('a downloaded book remains readable without an EPUB URL', (
    tester,
  ) async {
    sqfliteFfiInit();
    final store = AppDatabase(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    final libraryRepository = LibraryRepository(store);
    final readerRepository = ReaderRepository(store);
    const book = Book(
      key: 'gutenberg:11',
      title: 'Alice',
      author: 'Carroll',
      source: 'gutenberg',
    );
    late int profile;
    late LibraryProvider library;
    await tester.runAsync(() async {
      profile = await ProfileRepository(store).create('Reader');
      await libraryRepository.save(profile, book);
      await readerRepository.saveDownload(
        profile,
        book.key,
        '$profile/11.epub',
        123,
      );
      library = LibraryProvider(libraryRepository, profile);
      await library.refresh();
    });
    final storage = EbookStorage(
      readerRepository,
      directory: () async => Directory.systemTemp,
    );
    final activity = ActivityProvider(ActivityRepository(store), profile, 15);
    final books = BooksProvider(_OfflineBooksRepository());
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: library),
          ChangeNotifierProvider.value(value: activity),
          ChangeNotifierProvider.value(value: books),
          Provider<ReaderRepository>.value(value: readerRepository),
          Provider<EbookStorage>.value(value: storage),
        ],
        child: const MaterialApp(home: BookDetailsScreen(book)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Read offline'), 250);
    expect(find.text('Read offline'), findsOneWidget);
    expect(find.text('Find free editions'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    library.dispose();
    activity.dispose();
    books.dispose();
    storage.close();
    await tester.runAsync(store.close);
  });
}
