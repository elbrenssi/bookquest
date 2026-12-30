import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../../../core/api/catalogue_exception.dart';
import '../models/book.dart';

class GutenbergPage {
  const GutenbergPage(this.books, this.hasMore);
  final List<Book> books;
  final bool hasMore;
}

/// Official machine-readable OPDS feeds. Search entries do not imply a verified
/// EPUB: check the book's acquisition feed and rights before enabling downloads.
class GutenbergCatalogueService {
  GutenbergCatalogueService(this.client);
  final http.Client client;
  Future<XmlDocument> _feed(Uri uri) async {
    try {
      final response = await client
          .get(uri, headers: {'Accept': 'application/atom+xml'})
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw const CatalogueException(
          'Project Gutenberg is temporarily unavailable. Please retry later.',
        );
      }
      final doc = XmlDocument.parse(response.body);
      if (doc.rootElement.name.local != 'feed') {
        throw const FormatException('Not an OPDS feed');
      }
      return doc;
    } on TimeoutException {
      throw const CatalogueException(
        'Both free-book catalogues are slow right now. Please retry shortly. Downloaded books still work offline.',
      );
    } on http.ClientException {
      throw const CatalogueException(
        'Could not connect to either free-book catalogue. Check this device’s internet connection and retry.',
      );
    } on FormatException {
      throw const CatalogueException(
        'Project Gutenberg returned unreadable catalogue data. Please retry later.',
      );
    }
  }

  Future<GutenbergPage> search(
    String query, {
    int page = 1,
    String? category,
  }) async {
    final terms = [
      query.trim(),
      if (category != null) 's.$category',
    ].where((s) => s.isNotEmpty).join(' ');
    final feed = await _feed(
      Uri.https('www.gutenberg.org', '/ebooks/search.opds/', {
        if (terms.isNotEmpty) 'query': terms,
        if (page > 1) 'start_index': '${(page - 1) * 25 + 1}',
      }),
    );
    return parseSearch(feed);
  }

  static GutenbergPage parseSearch(XmlDocument feed) {
    final books = <Book>[];
    for (final entry in feed.rootElement.childElements.where(
      (e) => e.name.local == 'entry',
    )) {
      final identifier = _text(entry, 'id');
      final uri = Uri.tryParse(identifier);
      final match = uri == null || !trusted(uri)
          ? null
          : RegExp(r'^/ebooks/(\d+)(?:\.opds)?/?$').firstMatch(uri.path);
      if (match == null) {
        continue;
      } // Ignore author/subject navigation entries.
      final title = _text(entry, 'title');
      final author = _text(entry, 'content');
      books.add(
        Book(
          key: 'gutenberg:${match.group(1)}',
          title: title.isEmpty ? 'Untitled' : title,
          author: author.isEmpty ? 'Unknown author' : author,
          source: 'gutenberg',
        ),
      );
    }
    final next = feed.rootElement.childElements.any(
      (e) => e.name.local == 'link' && e.getAttribute('rel') == 'next',
    );
    return GutenbergPage(books, next);
  }

  Future<Book> details(Book book) async {
    final id = RegExp(r'^gutenberg:(\d+)$').firstMatch(book.key)?.group(1);
    if (id == null) {
      throw const CatalogueException('Invalid Gutenberg edition.');
    }
    final feed = await _feed(
      Uri.https('www.gutenberg.org', '/ebooks/$id.opds'),
    );
    return parseDetails(book, feed);
  }

  static Book parseDetails(Book book, XmlDocument feed) {
    String? epub, cover;
    for (final entry in feed.rootElement.childElements.where(
      (e) => e.name.local == 'entry',
    )) {
      // Rights are checked per acquisition entry, never assumed from search.
      final rights = _text(entry, 'rights').trim().toLowerCase();
      if (rights != 'public domain in the usa.') {
        continue;
      }
      for (final link in entry.childElements.where(
        (e) => e.name.local == 'link',
      )) {
        final url = Uri.tryParse(link.getAttribute('href')?.trim() ?? '');
        if (url == null || !trusted(url)) {
          continue;
        }
        final rel = link.getAttribute('rel') ?? '';
        if (link.getAttribute('type') == 'application/epub+zip' &&
            rel.startsWith('http://opds-spec.org/acquisition')) {
          if (epub == null || url.path.contains('.noimages')) {
            epub = url.toString();
          }
        }
        if (rel == 'http://opds-spec.org/image') {
          cover = url.toString();
        }
      }
    }
    return Book(
      key: book.key,
      title: book.title,
      author: book.author,
      source: 'gutenberg',
      coverUrl: cover ?? book.cover,
      description: book.description,
      subjects: book.subjects,
      epubUrl: epub,
    );
  }

  static bool trusted(Uri uri) =>
      uri.scheme == 'https' &&
      uri.userInfo.isEmpty &&
      (uri.host == 'gutenberg.org' || uri.host.endsWith('.gutenberg.org'));
  static String _text(XmlElement element, String tag) =>
      element.childElements
          .where((e) => e.name.local == tag)
          .firstOrNull
          ?.innerText
          .trim() ??
      '';
}
