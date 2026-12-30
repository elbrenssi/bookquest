import 'dart:convert';
import 'dart:async';

import '../../../core/api/catalogue_exception.dart';

import 'package:http/http.dart' as http;

import 'gutenberg_catalogue_service.dart';

class BooksApiService {
  BooksApiService({
    http.Client? client,
    this.freeRequestTimeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();
  final Duration freeRequestTimeout;
  late final GutenbergCatalogueService gutenberg = GutenbergCatalogueService(
    _client,
  );
  final http.Client _client;
  static const pageSize = 20;
  Future<Map<String, dynamic>> _get(
    Uri uri, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final name = uri.host == 'gutendex.com'
        ? 'The free ebook catalogue'
        : 'Open Library';
    try {
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(timeout);
      if (response.statusCode == 429) {
        throw CatalogueException(
          '$name is busy. Please wait a moment and retry.',
        );
      }
      if (response.statusCode != 200) {
        throw CatalogueException(
          '$name returned an error (${response.statusCode}). Please retry later.',
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Expected catalogue data');
      }
      return data;
    } on TimeoutException {
      throw CatalogueException(
        '$name took too long to respond. Please retry. Your saved library still works offline.',
      );
    } on http.ClientException {
      throw CatalogueException(
        'Could not connect to $name. Check that this device has internet access, then retry.',
      );
    } on FormatException {
      throw CatalogueException(
        '$name sent an unreadable response. Please retry later.',
      );
    }
  }

  Future<List<dynamic>> searchBooks(
    String query, {
    int page = 1,
    String? category,
  }) async {
    final data = await _get(
      Uri.https('openlibrary.org', '/search.json', {
        'q': query.trim().isEmpty
            ? 'subject:${category ?? 'fiction'}'
            : query.trim(),
        if (category != null && query.trim().isNotEmpty) 'subject': category,
        'limit': '$pageSize',
        'page': '$page',
        'fields': 'key,title,author_name,first_publish_year,cover_i,subject',
      }),
    );
    return data['docs'] as List? ?? [];
  }

  Future<Map<String, dynamic>> freeBooks(
    String query, {
    int page = 1,
    String? category,
  }) async => _get(
    Uri.https('gutendex.com', '/books/', {
      // Avoid redundant filters and page=1: uncached compound queries can be
      // much slower. The repository checks copyright and EPUB availability.
      if (page > 1) 'page': '$page',
      if (query.trim().isNotEmpty) 'search': query.trim().toLowerCase(),
      'topic': ?category,
    }),
    timeout: freeRequestTimeout,
  );
  Future<String> description(String key) async {
    if (!RegExp(r'^/works/OL\d+W$').hasMatch(key)) {
      return 'No description available.';
    }
    final data = await _get(Uri.https('openlibrary.org', '$key.json'));
    final description = data['description'];
    return description is String
        ? description
        : description is Map
        ? description['value']?.toString() ?? 'No description available.'
        : 'No description available.';
  }

  void close() => _client.close();
}
