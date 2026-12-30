import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:xml/xml.dart';
import 'package:bookquest/features/books/models/book.dart';
import 'package:bookquest/features/books/repositories/books_repository.dart';
import 'package:bookquest/features/books/services/books_api_service.dart';
import 'package:bookquest/features/books/services/gutenberg_catalogue_service.dart';

const searchFeed = '''<feed xmlns="http://www.w3.org/2005/Atom">
<link rel="next" href="/ebooks/search.opds/?query=alice&amp;start_index=26"/>
<entry><id>https://www.gutenberg.org/ebooks/authors/search.opds/?query=alice</id><title>Authors</title></entry>
<entry><id>https://www.gutenberg.org/ebooks/11.opds</id><title>Alice</title><content type="text">Lewis Carroll</content></entry>
<entry><id>https://example.com/ebooks/99.opds</id><title>Wrong host</title></entry>
</feed>''';
String acquisition({String rights = 'Public domain in the USA.'}) =>
    '''<feed xmlns="http://www.w3.org/2005/Atom">
<entry><id>https://www.gutenberg.org/ebooks/11</id><title>Alice</title><rights>$rights</rights>
<link type="application/epub+zip" rel="http://opds-spec.org/acquisition" href="https://www.gutenberg.org/ebooks/11.epub3.images"/>
<link type="application/epub+zip" rel="http://opds-spec.org/acquisition" href="https://www.gutenberg.org/ebooks/11.epub.noimages"/>
<link type="image/jpeg" rel="http://opds-spec.org/image" href="https://www.gutenberg.org/cache/epub/11/cover.jpg"/>
</entry></feed>''';
void main() {
  test('slow Gutendex switches to official OPDS and subsequent pages skip Gutendex', () async {
    var primary = 0;
    final api = BooksApiService(
      freeRequestTimeout: const Duration(milliseconds: 10),
      client: MockClient((request) async {
        if (request.url.host == 'gutendex.com') {
          primary++;
          return Completer<http.Response>().future;
        }
        expect(request.url.path, '/ebooks/search.opds/');
        if (request.url.queryParameters['start_index'] != null) {
          expect(request.url.queryParameters['start_index'], '26');
        }
        return http.Response(searchFeed, 200);
      }),
    );
    final repository = BooksRepository(api);
    final first = await repository.discover('alice', free: true);
    expect(first.books.single.key, 'gutenberg:11');
    expect(first.books.single.epubUrl, isNull);
    expect(first.hasMore, true);
    expect(first.notice, contains('Project Gutenberg'));
    await repository.discover('alice', page: 2, free: true);
    expect(primary, 1);
    api.close();
  });
  test(
    'server failure falls back and details verify a real acquisition link',
    () async {
      final api = BooksApiService(
        client: MockClient((request) async {
          if (request.url.host == 'gutendex.com') {
            return http.Response('Unavailable', 503);
          }
          return http.Response(
            request.url.path.endsWith('11.opds') ? acquisition() : searchFeed,
            200,
          );
        }),
      );
      final repository = BooksRepository(api);
      final result = await repository.discover('alice', free: true);
      final book = await repository.details(result.books.single);
      expect(book.key, 'gutenberg:11');
      expect(book.hasFreeEpub, true);
      expect(book.epubUrl, 'https://www.gutenberg.org/ebooks/11.epub.noimages');
      api.close();
    },
  );
  test(
    'rights must explicitly confirm public domain before enabling download',
    () {
      const book = Book(
        key: 'gutenberg:11',
        title: 'Alice',
        author: 'Carroll',
        source: 'gutenberg',
      );
      for (final rights in ['Copyrighted', 'Unknown', '']) {
        expect(
          GutenbergCatalogueService.parseDetails(
            book,
            XmlDocument.parse(acquisition(rights: rights)),
          ).hasFreeEpub,
          false,
        );
      }
    },
  );
  test(
    'acquisition feeds cannot enable external or non-HTTPS download URLs',
    () {
      const book = Book(
        key: 'gutenberg:11',
        title: 'Alice',
        author: 'Carroll',
        source: 'gutenberg',
      );
      final xml = acquisition().replaceAll(
        'https://www.gutenberg.org',
        'https://example.com',
      );
      expect(
        GutenbergCatalogueService.parseDetails(
          book,
          XmlDocument.parse(xml),
        ).hasFreeEpub,
        false,
      );
    },
  );
  test('empty Gutendex results do not trigger another service', () async {
    final api = BooksApiService(
      client: MockClient((request) async {
        expect(request.url.host, 'gutendex.com');
        return http.Response('{"results":[],"next":null}', 200);
      }),
    );
    expect(
      (await BooksRepository(api).discover('no match', free: true)).books,
      isEmpty,
    );
    api.close();
  });
  test('both services failing returns a user-readable error', () async {
    final api = BooksApiService(
      client: MockClient((_) async => throw http.ClientException('Offline')),
    );
    await expectLater(
      BooksRepository(api).discover('alice', free: true),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('internet connection'),
        ),
      ),
    );
    api.close();
  });
  test(
    'switching catalogues during pagination restarts at the first direct page',
    () async {
      final api = BooksApiService(
        client: MockClient((request) async {
          if (request.url.host == 'gutendex.com') {
            if (request.url.queryParameters['page'] == '2') {
              return http.Response('Unavailable', 503);
            }
            return http.Response(
              '{"results":[],"next":"https://gutendex.com/books/?page=2"}',
              200,
            );
          }
          expect(request.url.queryParameters.containsKey('start_index'), false);
          return http.Response(searchFeed, 200);
        }),
      );
      final repo = BooksRepository(api);
      await repo.discover('alice', free: true);
      final switched = await repo.discover('alice', page: 2, free: true);
      expect(switched.page, 1);
      expect(switched.books.single.key, 'gutenberg:11');
      api.close();
    },
  );
}
