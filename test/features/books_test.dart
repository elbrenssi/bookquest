import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:bookquest/features/books/models/book.dart';
import 'package:bookquest/features/books/repositories/books_repository.dart';
import 'package:bookquest/features/books/services/books_api_service.dart';

void main() {
  test(
    'Open Library tolerates missing metadata and does not claim a free EPUB',
    () {
      final book = Book.fromJson({'key': '/works/OL1W'});
      expect(book.title, 'Untitled');
      expect(book.author, 'Unknown author');
      expect(book.hasFreeEpub, false);
      expect(Book.fromRow(book.toRow()).key, book.key);
    },
  );
  test('Gutendex needs explicit copyright=false for free EPUB', () {
    Map<String, dynamic> row(Object? copyright) => {
      'id': 1,
      'title': 'A',
      'copyright': copyright,
      'formats': {'application/epub+zip': 'https://www.gutenberg.org/1.epub'},
    };
    expect(Book.fromGutendex(row(false)).hasFreeEpub, true);
    expect(Book.fromGutendex(row(null)).hasFreeEpub, false);
    expect(Book.fromGutendex(row(true)).hasFreeEpub, false);
    expect(Book.fromGutendex(row(false)).key, 'gutenberg:1');
  });
  test('search supports title/author query, category and pagination', () async {
    final api = BooksApiService(
      client: MockClient((request) async {
        expect(request.url.host, 'openlibrary.org');
        expect(request.url.queryParameters['q'], 'Ursula Le Guin');
        expect(request.url.queryParameters['page'], '2');
        expect(request.url.queryParameters['subject'], 'fantasy');
        return http.Response(
          jsonEncode({
            'docs': [
              {'key': '/works/OL1W', 'title': 'A Wizard'},
            ],
          }),
          200,
        );
      }),
    );
    expect(
      (await BooksRepository(api).searchBooks(
        'Ursula Le Guin',
        page: 2,
        category: 'fantasy',
      )).single.title,
      'A Wizard',
    );
    api.close();
  });
  test(
    'API errors propagate, empty results are valid, Gutendex next is respected',
    () async {
      final broken = BooksApiService(
        client: MockClient((_) async => http.Response('Unavailable', 503)),
      );
      await expectLater(broken.searchBooks('anything'), throwsException);
      broken.close();
      final empty = BooksApiService(
        client: MockClient((_) async => http.Response('{"docs":[]}', 200)),
      );
      expect(await empty.searchBooks('anything'), isEmpty);
      empty.close();
      final free = BooksApiService(
        client: MockClient((request) async {
          expect(request.url.queryParameters.containsKey('copyright'), false);
          expect(request.url.queryParameters.containsKey('page'), false);
          return http.Response('{"results":[],"next":null}', 200);
        }),
      );
      expect(
        (await BooksRepository(free).discover('', free: true)).hasMore,
        false,
      );
      free.close();
    },
  );
  test('free catalogue uses a simple normalized query and verifies rights and EPUBs locally', () async {
    final api = BooksApiService(
      client: MockClient((request) async {
        expect(request.url.queryParameters, {'search': 'alice'});
        return http.Response(
          jsonEncode({
            'next': null,
            'results': [
              {
                'id': 11,
                'title': 'Alice',
                'copyright': false,
                'formats': {
                  'application/epub+zip':
                      'https://www.gutenberg.org/ebooks/11.epub3.images',
                },
              },
              {
                'id': 12,
                'title': 'Restricted',
                'copyright': true,
                'formats': {
                  'application/epub+zip': 'https://www.gutenberg.org/12.epub',
                },
              },
              {'id': 13, 'title': 'No EPUB', 'copyright': false, 'formats': {}},
              {
                'title': 'Missing identifier',
                'copyright': false,
                'formats': {},
              },
            ],
          }),
          200,
        );
      }),
    );
    final results = await BooksRepository(api).discover(' Alice ', free: true);
    expect(results.books.map((b) => b.key), ['gutenberg:11']);
    api.close();
  });
  test('free catalogue preserves category and pagination', () async {
    final api = BooksApiService(
      client: MockClient((request) async {
        expect(request.url.queryParameters, {
          'search': 'alice',
          'page': '2',
          'topic': 'fantasy',
        });
        return http.Response('{"results":[],"next":null}', 200);
      }),
    );
    await api.freeBooks('Alice', page: 2, category: 'fantasy');
    api.close();
  });
  test(
    'connection, busy-service and unreadable-response errors are actionable',
    () async {
      for (final response in [
        http.Response('', 429),
        http.Response('<html>Unavailable</html>', 200),
      ]) {
        final api = BooksApiService(client: MockClient((_) async => response));
        await expectLater(
          api.freeBooks('alice'),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('catalogue'),
            ),
          ),
        );
        api.close();
      }
      final offline = BooksApiService(
        client: MockClient(
          (_) async => throw http.ClientException('network unavailable'),
        ),
      );
      await expectLater(
        offline.freeBooks('alice'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('internet access'),
          ),
        ),
      );
      offline.close();
    },
  );
}
