import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/action_helpers.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/reader_provider.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key});
  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen>
    with WidgetsBindingObserver {
  bool _allowPop = false, _leaving = false;
  final _scroll = ScrollController();
  ReaderProvider? _reader;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reader = context.read<ReaderProvider>();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reader?.resume();
    } else {
      _reader?.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (_leaving) {
      return;
    }
    _leaving = true;
    await _reader!.finishSession();
    if (mounted) {
      setState(() => _allowPop = true);
      Navigator.pop(context);
    }
  }

  void _top() {
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  Future<void> _contents(bool bookmarks) async {
    final reader = _reader!;
    reader.pause();
    final position = await showModalBottomSheet<(int, int)>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .7,
          child: ListView(
            children: [
              ListTile(title: Text(bookmarks ? 'Bookmarks' : 'Chapters')),
              if (bookmarks && reader.bookmarks.isEmpty)
                const ListTile(
                  title: Text(
                    'No bookmarks yet. Use the bookmark button while reading.',
                  ),
                ),
              if (bookmarks)
                for (final mark in reader.bookmarks)
                  ListTile(
                    title: Text(mark['label'] as String),
                    subtitle: Text(
                      'Chapter ${(mark['chapter'] as int) + 1}, passage ${(mark['paragraph'] as int) + 1}',
                    ),
                    onTap: () => Navigator.pop(context, (
                      mark['chapter'] as int,
                      mark['paragraph'] as int,
                    )),
                  ),
              if (!bookmarks)
                for (var i = 0; i < reader.document!.chapters.length; i++)
                  ListTile(
                    title: Text(reader.document!.chapters[i].title),
                    selected: i == reader.chapter,
                    onTap: () => Navigator.pop(context, (i, 0)),
                  ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    reader.resume();
    if (position != null) {
      await reader.jump(position.$1, position.$2);
      _top();
    }
  }

  @override
  Widget build(BuildContext context) {
    final reader = context.watch<ReaderProvider>();
    final profile = context.watch<ProfileProvider>();
    final font =
        (double.tryParse(profile.preferences['font_size'] ?? '20') ?? 20).clamp(
          14.0,
          30.0,
        );
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_leave());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            reader.book.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          leading: IconButton(
            tooltip: 'Save and close',
            onPressed: _leave,
            icon: const Icon(Icons.arrow_back),
          ),
          actions: [
            if (reader.document != null) ...[
              IconButton(
                tooltip: 'Chapters',
                onPressed: () => _contents(false),
                icon: const Icon(Icons.list),
              ),
              IconButton(
                tooltip: 'Bookmarks',
                onPressed: () => _contents(true),
                icon: const Icon(Icons.bookmarks_outlined),
              ),
            ],
          ],
        ),
        body: reader.loading
            ? const Center(child: CircularProgressIndicator())
            : reader.document == null
            ? EmptyState(
                reader.error ?? 'Could not open this ebook.',
                action: TextButton(
                  onPressed: reader.open,
                  child: const Text('Retry'),
                ),
              )
            : SafeArea(
                child: Column(
                  children: [
                    if (reader.error != null)
                      MaterialBanner(
                        content: Text(reader.error!),
                        actions: [
                          TextButton(
                            onPressed: () => reader.checkpoint(),
                            child: const Text('Retry save'),
                          ),
                        ],
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              reader.document!.chapters[reader.chapter].title,
                              maxLines: 2,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Smaller text',
                            onPressed: font <= 14
                                ? null
                                : () => perform(
                                    context,
                                    () => profile.setPreference(
                                      'font_size',
                                      '${font - 2}',
                                    ),
                                  ),
                            icon: const Icon(Icons.text_decrease),
                          ),
                          IconButton(
                            tooltip: 'Larger text',
                            onPressed: font >= 30
                                ? null
                                : () => perform(
                                    context,
                                    () => profile.setPreference(
                                      'font_size',
                                      '${font + 2}',
                                    ),
                                  ),
                            icon: const Icon(Icons.text_increase),
                          ),
                          IconButton(
                            tooltip: 'Toggle bookmark',
                            onPressed: () =>
                                perform(context, reader.toggleBookmark),
                            icon: Icon(
                              reader.bookmarks.any(
                                    (b) =>
                                        b['chapter'] == reader.chapter &&
                                        b['paragraph'] == reader.paragraph,
                                  )
                                  ? Icons.bookmark
                                  : Icons.bookmark_outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: SingleChildScrollView(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
                            child: SelectableText(
                              reader.text,
                              style: TextStyle(fontSize: font, height: 1.7),
                            ),
                          ),
                        ),
                      ),
                    ),
                    LinearProgressIndicator(value: reader.fraction),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Previous passage',
                            onPressed:
                                reader.chapter == 0 && reader.paragraph == 0
                                ? null
                                : () async {
                                    await reader.move(-1);
                                    _top();
                                  },
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Expanded(
                            child: Text(
                              'Chapter ${reader.chapter + 1}/${reader.document!.chapters.length} · Passage ${reader.paragraph + 1}/${reader.document!.chapters[reader.chapter].paragraphs.length}',
                              textAlign: TextAlign.center,
                            ),
                          ),
                          if (reader.last)
                            FilledButton(
                              onPressed: () => perform(
                                context,
                                reader.complete,
                                success: 'Book completed!',
                              ),
                              child: const Text('Finish'),
                            )
                          else
                            IconButton(
                              tooltip: 'Next passage',
                              onPressed: () async {
                                await reader.move(1);
                                _top();
                              },
                              icon: const Icon(Icons.chevron_right),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
