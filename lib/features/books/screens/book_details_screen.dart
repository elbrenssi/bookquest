import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/action_helpers.dart';
import '../../../core/api/catalogue_exception.dart';
import '../../library/models/library_entry.dart';
import '../../library/providers/library_provider.dart';
import '../../challenges/providers/activity_provider.dart';
import '../../reader/providers/reader_provider.dart';
import '../../reader/repositories/reader_repository.dart';
import '../../reader/services/ebook_storage.dart';
import '../../reader/screens/reader_screen.dart';
import '../models/book.dart';
import '../providers/books_provider.dart';
import '../widgets/book_tile.dart';

Future<void> openBookDetails(BuildContext context, Book book) async =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => BookDetailsScreen(book)),
    );

class BookDetailsScreen extends StatefulWidget {
  const BookDetailsScreen(this.book, {super.key});
  final Book book;
  @override
  State<BookDetailsScreen> createState() => _BookDetailsScreenState();
}

class _BookDetailsScreenState extends State<BookDetailsScreen> {
  late Book _book;
  bool _busy = false, _loadingDetails = false;
  double? _downloadProgress;
  String? _detailError;
  @override
  void initState() {
    super.initState();
    _book = widget.book;
    WidgetsBinding.instance.addPostFrameCallback((_) => _details());
  }

  Future<void> _details() async {
    if (!mounted ||
        (_book.source == 'openlibrary' && _book.description != null) ||
        (_book.source == 'gutenberg' && _book.hasFreeEpub)) {
      return;
    }
    setState(() {
      _loadingDetails = true;
      _detailError = null;
    });
    try {
      final book = await context.read<BooksProvider>().repository.details(
        _book,
      );
      if (mounted) {
        setState(() => _book = book);
      }
    } catch (failure) {
      if (mounted) {
        setState(
          () => _detailError = failure is CatalogueException ? failure.message : 'Could not check this edition. Check your connection and retry.',
        );
      }
    }
    if (mounted) {
      setState(() => _loadingDetails = false);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    await perform(context, action);
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  Future<void> _read() async {
    final library = context.read<LibraryProvider>();
    final activity = context.read<ActivityProvider>();
    final repository = context.read<ReaderRepository>();
    final storage = context.read<EbookStorage>();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider(
          create: (_) =>
              ReaderProvider(repository, storage, library.profileId, _book)
                ..open(),
          child: const ReaderScreen(),
        ),
      ),
    );
    await library.refresh();
    await activity.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final storage = context.read<EbookStorage>();
    final activity = context.read<ActivityProvider>();
    final entry = library.entry(_book.key);
    return Scaffold(
      appBar: AppBar(title: const Text('Book details')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 28),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF243D8C), Color(0xFF506FD4)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x660A173D),
                          blurRadius: 18,
                          offset: Offset(8, 10),
                        ),
                      ],
                    ),
                    child: BookCover(_book, width: 150, height: 220),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _book.title,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                _book.author,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_book.firstPublishYear != null)
                Text('First published ${_book.firstPublishYear}'),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  Chip(
                    label: Text(
                      _book.source == 'gutenberg'
                          ? 'Project Gutenberg'
                          : 'Open Library',
                    ),
                  ),
                  if (_book.hasFreeEpub)
                    const Chip(label: Text('Free EPUB edition')),
                ],
              ),
              const SizedBox(height: 12),
              if (_busy) LinearProgressIndicator(value: _downloadProgress),
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        if (entry == null) {
                          await library.save(_book);
                        } else if (await confirm(
                          context,
                          'Remove from library?',
                          'This removes saved progress, bookmarks, reading sessions, and this profile’s download for this book.',
                        )) {
                          await storage.remove(library.profileId, _book.key);
                          await library.remove(_book.key);
                          if (mounted) {
                            await activity.refresh();
                          }
                        }
                      }),
                icon: Icon(entry == null ? Icons.add : Icons.check),
                label: Text(
                  entry == null ? 'Save to library' : 'Saved · Remove',
                ),
              ),
              if (entry != null) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey(entry.status),
                  initialValue: entry.status,
                  decoration: const InputDecoration(
                    labelText: 'Reading status',
                  ),
                  items: [
                    for (final status in readingStatuses)
                      DropdownMenuItem(value: status, child: Text(status)),
                  ],
                  onChanged: _busy
                      ? null
                      : (status) => _run(() async {
                          await library.setStatus(_book.key, status!);
                          if (mounted) {
                            await activity.refresh();
                          }
                        }),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: entry.fraction),
                Text('${(entry.fraction * 100).round()}% through this edition'),
              ],
              // A downloaded file can be opened without an online catalogue URL.
              if (entry?.downloaded == true) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy ? null : _read,
                  icon: const Icon(Icons.menu_book),
                  label: const Text('Read offline'),
                ),
              ],
              if (_book.hasFreeEpub) ...[
                const SizedBox(height: 16),
                const Text(
                  'Public domain in the USA according to the catalogue. Copyright may differ in your country. '
                  'Only download if this edition is legally available where you live.',
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          if (!await confirm(
                            context,
                            'Download free EPUB?',
                            'Confirm that you may legally download this Project Gutenberg edition in your country. Up to 30 MB will be stored on this device.',
                          )) {
                            return;
                          }
                          await library.save(_book);
                          if (!mounted) {
                            return;
                          }
                          await storage.download(library.profileId, _book, (
                            progress,
                          ) {
                            if (mounted) {
                              setState(() => _downloadProgress = progress);
                            }
                          });
                          await library.refresh();
                          if (mounted) {
                            setState(() => _downloadProgress = null);
                          }
                        }),
                  icon: const Icon(Icons.download_outlined),
                  label: Text(
                    entry?.downloaded == true
                        ? 'Download again'
                        : 'Download EPUB',
                  ),
                ),
              ] else if (entry?.downloaded != true &&
                  _book.source == 'gutenberg') ...[
                const SizedBox(height: 16),
                if (_loadingDetails) const LinearProgressIndicator(),
                Text(
                  _loadingDetails
                      ? 'Checking free EPUB availability with Project Gutenberg…'
                      : _detailError ?? 'No supported public-domain EPUB was confirmed for this edition.',
                ),
                if (_detailError != null)
                  TextButton(
                    onPressed: _details,
                    child: const Text('Retry availability check'),
                  ),
              ] else if (entry?.downloaded != true) ...[
                const SizedBox(height: 16),
                const Text(
                  'This discovery record does not include a verified free full-text edition.',
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final search = context.read<BooksProvider>();
                    search.query = _book.title;
                    Navigator.pushNamed(context, '/books');
                    await search.filter(free: true);
                  },
                  icon: const Icon(Icons.search),
                  label: const Text('Find free editions'),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                'About this book',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (_loadingDetails) const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                _book.description ??
                    _detailError ??
                    'No description available.',
              ),
              if (_detailError != null)
                TextButton(
                  onPressed: _details,
                  child: const Text('Retry description'),
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 6,
                children: [
                  for (final subject in _book.subjects.take(8))
                    Chip(label: Text(subject)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
