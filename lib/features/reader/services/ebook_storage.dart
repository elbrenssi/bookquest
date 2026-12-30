import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../books/models/book.dart';
import '../models/epub_document.dart';
import '../repositories/reader_repository.dart';

class EbookStorage {
  EbookStorage(this.repository, {http.Client? client, required this.directory})
    : _client = client ?? http.Client();
  final ReaderRepository repository;
  final http.Client _client;
  final Future<Directory> Function() directory;
  static const maxBytes = 30 * 1024 * 1024;
  Future<File> file(String relative) async {
    final root = p.join((await directory()).path, 'ebooks');
    final full = p.normalize(p.join(root, relative));
    if (!p.isWithin(root, full)) {
      throw StateError('Invalid ebook path.');
    }
    return File(full);
  }

  Future<EpubDocument> open(int profile, Book book) async {
    final row = await repository.download(profile, book.key);
    if (row == null) {
      throw StateError('Download this free ebook first.');
    }
    final local = await file(row['relative_path'] as String);
    final backup = File('${local.path}.previous');
    if (!await local.exists() && await backup.exists()) {
      await backup.rename(local.path);
    }
    if (!await local.exists()) {
      throw StateError(
        'The downloaded file is missing. Download it again while online.',
      );
    }
    if (await local.length() > maxBytes) {
      throw StateError('EPUB is too large.');
    }
    final bytes = await local.readAsBytes();
    return Isolate.run(() => parseEpub(bytes));
  }

  bool _trusted(Uri uri) =>
      uri.scheme == 'https' &&
      (uri.host == 'gutenberg.org' || uri.host.endsWith('.gutenberg.org')) &&
      uri.userInfo.isEmpty;
  Future<void> download(
    int profile,
    Book book,
    void Function(double?) progress,
  ) async {
    if (!book.hasFreeEpub || !RegExp(r'^gutenberg:\d+$').hasMatch(book.key)) {
      throw StateError(
        'No verified free EPUB edition is available for this discovery result.',
      );
    }
    var url = Uri.parse(book.epubUrl!);
    http.StreamedResponse? response;
    for (var redirects = 0; redirects < 5; redirects++) {
      if (!_trusted(url)) {
        throw StateError(
          'The ebook must be served over HTTPS by Project Gutenberg.',
        );
      }
      final request = http.Request('GET', url)..followRedirects = false;
      response = await _client
          .send(request)
          .timeout(const Duration(seconds: 25));
      if ([301, 302, 303, 307, 308].contains(response.statusCode)) {
        final location = response.headers['location'];
        await response.stream.drain<void>();
        if (location == null) {
          throw StateError('Invalid download redirect.');
        }
        url = url.resolve(location);
        continue;
      }
      break;
    }
    if (response == null || response.statusCode != 200) {
      throw StateError('Ebook download failed. Please retry later.');
    }
    if ((response.contentLength ?? 0) > maxBytes) {
      throw StateError('EPUB exceeds the 30 MB limit.');
    }
    final relative = '$profile/${book.key.split(':').last}.epub';
    final destination = await file(relative);
    await destination.parent.create(recursive: true);
    final partial = File('${destination.path}.part');
    final sink = partial.openWrite();
    var received = 0;
    try {
      await for (final bytes in response.stream.timeout(
        const Duration(seconds: 30),
      )) {
        received += bytes.length;
        if (received > maxBytes) {
          throw StateError('EPUB exceeds the 30 MB limit.');
        }
        sink.add(bytes);
        progress(
          (response.contentLength ?? 0) <= 0
              ? null
              : (received / response.contentLength!).clamp(0, 1),
        );
      }
      await sink.flush();
      await sink.close();
      if (response.contentLength != null &&
          received != response.contentLength) {
        throw StateError('Incomplete ebook download. Please retry.');
      }
      // Validate before promoting a file or persisting a successful download.
      final bytes = Uint8List.fromList(await partial.readAsBytes());
      await Isolate.run(() => parseEpub(bytes));
      final backup = File('${destination.path}.previous');
      if (await destination.exists()) {
        if (await backup.exists()) {
          await backup.delete();
        }
        await destination.rename(backup.path);
      }
      try {
        await partial.rename(destination.path);
        await repository.saveDownload(profile, book.key, relative, received);
      } catch (_) {
        if (await destination.exists()) {
          await destination.delete();
        }
        if (await backup.exists()) {
          await backup.rename(destination.path);
        }
        rethrow;
      }
      if (await backup.exists()) {
        await backup.delete();
      }
    } catch (_) {
      await sink.close();
      if (await partial.exists()) {
        await partial.delete();
      }
      rethrow;
    }
  }

  Future<void> remove(int profile, String book) async {
    final row = await repository.download(profile, book);
    if (row != null) {
      final local = await file(row['relative_path'] as String);
      for (final suffix in ['', '.part', '.previous']) {
        final candidate = File('${local.path}$suffix');
        if (await candidate.exists()) {
          await candidate.delete();
        }
      }
      await repository.deleteDownload(profile, book);
    }
  }

  Future<void> removeAll(int profile) async {
    for (final row in await repository.downloads(profile)) {
      await remove(profile, row['book_id'] as String);
    }
    // Includes interrupted downloads. Only this profile's directory is removed.
    final directory = (await file('$profile/unused')).parent;
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  void close() => _client.close();
}
