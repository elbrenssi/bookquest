import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bookquest/core/database/app_database.dart';
import 'package:bookquest/features/books/models/book.dart';
import 'package:bookquest/features/profile/repositories/profile_repository.dart';
import 'package:bookquest/features/library/repositories/library_repository.dart';
import 'package:bookquest/features/reader/repositories/reader_repository.dart';
import 'package:bookquest/features/reader/services/ebook_storage.dart';

import '../helpers/epub_fixture.dart';

void main() {
  sqfliteFfiInit();
  late Directory directory;
  late AppDatabase store;
  late ReaderRepository repository;
  late int profile;
  const book = Book(
    key: 'gutenberg:11',
    title: 'Alice',
    author: 'Carroll',
    source: 'gutenberg',
    epubUrl: 'https://www.gutenberg.org/11.epub',
  );
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('bookquest_ebook_');
    store = AppDatabase(databaseFactoryFfi, inMemoryDatabasePath);
    profile = await ProfileRepository(store).create('Reader');
    await LibraryRepository(store).save(profile, book);
    repository = ReaderRepository(store);
  });
  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });
  EbookStorage storage(http.Client client) => EbookStorage(
    repository,
    client: client,
    directory: () async => directory,
  );

  test('a real EPUB file can download, reopen offline and be removed without losing library data', () async {
    final bytes = fixture();
    final online = storage(
      MockClient((_) async => http.Response.bytes(bytes, 200)),
    );
    await online.download(profile, book, (_) {});
    final row = await repository.download(profile, book.key);
    expect(row!['relative_path'], '$profile/11.epub');
    expect(row['bytes'], bytes.length);
    expect(
      await (await online.file(row['relative_path'] as String)).exists(),
      true,
    );
    online.close();
    final offline = storage(
      MockClient((_) async => throw const SocketException('Offline')),
    );
    final document = await offline.open(profile, book);
    expect(document.chapters.length, 2);
    const partial = Book(
      key: 'gutenberg:11',
      title: 'Alice',
      author: 'Carroll',
      source: 'gutenberg',
    );
    expect((await offline.open(profile, partial)).chapters.length, 2);
    await repository.checkpoint(profile, book.key, 1, 0, .5);
    await offline.remove(profile, book.key);
    expect(await repository.download(profile, book.key), isNull);
    expect((await LibraryRepository(store).all(profile)).single.fraction, .5);
    offline.close();
  });
  test(
    'a failed re-download preserves the previously downloaded ebook',
    () async {
      var broken = false;
      final local = storage(
        MockClient(
          (_) async => broken
              ? http.Response('broken', 200)
              : http.Response.bytes(fixture(), 200),
        ),
      );
      await local.download(profile, book, (_) {});
      broken = true;
      await expectLater(
        local.download(profile, book, (_) {}),
        throwsA(anything),
      );
      expect((await local.open(profile, book)).chapters.length, 2);
      expect(await repository.download(profile, book.key), isNotNull);
      local.close();
    },
  );

  test('discovery records and untrusted URLs cannot download', () async {
    final local = storage(
      MockClient((_) async => throw StateError('Must not make request')),
    );
    await expectLater(
      local.download(
        profile,
        const Book(key: '/works/OL1W', title: 'A', author: 'B'),
        (_) {},
      ),
      throwsStateError,
    );
    await expectLater(
      local.download(
        profile,
        const Book(
          key: 'gutenberg:11',
          title: 'A',
          author: 'B',
          source: 'gutenberg',
          epubUrl: 'https://example.com/11.epub',
        ),
        (_) {},
      ),
      throwsStateError,
    );
    await expectLater(local.file('../outside.epub'), throwsStateError);
    local.close();
  });
  test('redirects to non-Gutenberg hosts are rejected', () async {
    final local = storage(
      MockClient(
        (_) async => http.Response(
          '',
          302,
          headers: {'location': 'https://example.com/ebook.epub'},
        ),
      ),
    );
    await expectLater(local.download(profile, book, (_) {}), throwsStateError);
    expect(await repository.download(profile, book.key), isNull);
    local.close();
  });
  test(
    'corrupt downloads leave no successful record or partial file',
    () async {
      final local = storage(
        MockClient((_) async => http.Response('Not an EPUB', 200)),
      );
      await expectLater(
        local.download(profile, book, (_) {}),
        throwsA(anything),
      );
      expect(await repository.download(profile, book.key), isNull);
      expect(await (await local.file('$profile/11.epub.part')).exists(), false);
      local.close();
    },
  );
  test(
    'server failure and offline download fail without changing SQLite',
    () async {
      for (final status in [404, 500, 429]) {
        final local = storage(
          MockClient((_) async => http.Response('unavailable', status)),
        );
        await expectLater(
          local.download(profile, book, (_) {}),
          throwsStateError,
        );
        local.close();
      }
      expect(await repository.download(profile, book.key), isNull);
    },
  );
  test('download cleanup never removes another profile’s files', () async {
    final second = await ProfileRepository(store).create('Other');
    await LibraryRepository(store).save(second, book);
    final local = storage(
      MockClient((_) async => http.Response.bytes(fixture(), 200)),
    );
    for (final id in [profile, second]) {
      await local.download(id, book, (_) {});
    }
    await local.removeAll(profile);
    expect(await repository.downloads(profile), isEmpty);
    expect((await local.open(second, book)).chapters.length, 2);
    local.close();
  });
  test('missing offline files produce a recoverable error', () async {
    final local = storage(
      MockClient((_) async => http.Response.bytes(fixture(), 200)),
    );
    await local.download(profile, book, (_) {});
    await (await local.file('$profile/11.epub')).delete();
    await expectLater(local.open(profile, book), throwsStateError);
    await local.download(profile, book, (_) {});
    expect((await local.open(profile, book)).chapters.length, 2);
    local.close();
  });
}
