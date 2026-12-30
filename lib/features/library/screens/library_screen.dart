import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/main_navigation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/action_helpers.dart';
import '../../books/screens/book_details_screen.dart';
import '../../books/widgets/book_tile.dart';
import '../providers/library_provider.dart';
import '../models/library_entry.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String? _status;
  int? _collection;
  List<Map<String, Object?>> _collections = [];
  Set<String> _members = {};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  Future<void> _reload() async {
    final library = context.read<LibraryProvider>();
    await perform(context, () async {
      final collections = await library.repository.collections(
        library.profileId,
      );
      final members = _collection == null
          ? <String>{}
          : await library.repository.collectionMembers(
              library.profileId,
              _collection!,
            );
      await library.refresh();
      if (mounted) {
        setState(() {
          _collections = collections;
          _members = members;
        });
      }
    });
  }

  Future<void> _manageCollections() async {
    final library = context.read<LibraryProvider>();
    final collection = _collections
        .where((c) => c['id'] == _collection)
        .firstOrNull;
    if (collection == null) {
      final name = await askText(context, 'New collection');
      if (name != null && mounted) {
        await perform(
          context,
          () => library.repository.createCollection(library.profileId, name),
        );
        await _reload();
      }
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Rename collection'),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            ListTile(
              title: const Text('Delete collection'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
            ListTile(
              title: const Text('Create another collection'),
              onTap: () => Navigator.pop(context, 'create'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    if (choice == 'rename') {
      final name = await askText(
        context,
        'Rename collection',
        initial: collection['name'] as String,
      );
      if (name != null && mounted) {
        await perform(
          context,
          () => library.repository.renameCollection(
            library.profileId,
            _collection!,
            name,
          ),
        );
      }
    } else if (choice == 'delete') {
      if (await confirm(
        context,
        'Delete collection?',
        'Books remain in your library.',
      )) {
        await library.repository.deleteCollection(
          library.profileId,
          _collection!,
        );
        _collection = null;
      }
    } else if (choice == 'create') {
      final name = await askText(context, 'New collection');
      if (name != null && mounted) {
        await perform(
          context,
          () => library.repository.createCollection(library.profileId, name),
        );
      }
    }
    if (mounted) {
      await _reload();
    }
  }

  Future<void> _assign(String book) async {
    final library = context.read<LibraryProvider>();
    final memberships = <int>{};
    for (final collection in _collections) {
      final id = collection['id'] as int;
      if ((await library.repository.collectionMembers(
        library.profileId,
        id,
      )).contains(book)) {
        memberships.add(id);
      }
    }
    if (!mounted) {
      return;
    }
    if (_collections.isEmpty) {
      await _manageCollections();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Add to collections')),
              for (final collection in _collections)
                CheckboxListTile(
                  title: Text(collection['name'] as String),
                  value: memberships.contains(collection['id']),
                  onChanged: (checked) async {
                    final id = collection['id'] as int;
                    await perform(sheet, () async {
                      await library.repository.collect(
                        library.profileId,
                        id,
                        book,
                        checked!,
                      );
                      if (sheet.mounted) {
                        setSheet(
                          () => checked
                              ? memberships.add(id)
                              : memberships.remove(id),
                        );
                      }
                    });
                  },
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted) {
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final entries = library.entries
        .where(
          (e) =>
              (_status == null || e.status == _status) &&
              (_collection == null || _members.contains(e.book.key)),
        )
        .toList();
    return Scaffold(
      drawer: const AppDrawer(),
      bottomNavigationBar: const MainNavigation(currentIndex: 2),
      appBar: AppBar(
        leading: const AppMenuButton(),
        title: const Text('My library'),
        actions: [
          IconButton(
            tooltip: 'Manage collections',
            onPressed: () => perform(context, _manageCollections),
            icon: const Icon(Icons.create_new_folder_outlined),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    for (final status in [null, ...readingStatuses])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(status ?? 'All books'),
                          selected: _status == status,
                          onSelected: (_) => setState(() => _status = status),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DropdownButtonFormField<int>(
                  key: ValueKey(
                    'collection:$_collection:${_collections.length}',
                  ),
                  initialValue: _collection,
                  decoration: const InputDecoration(labelText: 'Collection'),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All collections'),
                    ),
                    for (final collection in _collections)
                      DropdownMenuItem(
                        value: collection['id'] as int,
                        child: Text(collection['name'] as String),
                      ),
                  ],
                  onChanged: (value) async {
                    setState(() => _collection = value);
                    await _reload();
                  },
                ),
              ),
              if (library.loading) const LinearProgressIndicator(),
              if (library.error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(library.error!),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _reload,
                  child: entries.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            EmptyState(
                              'No books here yet.',
                              action: TextButton(
                                onPressed: () =>
                                    Navigator.pushNamed(context, '/books'),
                                child: const Text('Discover books'),
                              ),
                            ),
                          ],
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.all(16),
                          physics: const AlwaysScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 220,
                                mainAxisExtent: 270,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                              ),
                          itemCount: entries.length,
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            return BookGridCard(
                              entry.book,
                              subtitle:
                                  '${entry.status} · ${(entry.fraction * 100).round()}%${entry.downloaded ? ' · Offline' : ''}',
                              trailing: IconButton(
                                tooltip: 'Collections',
                                icon: const Icon(Icons.folder_outlined),
                                onPressed: () => perform(
                                  context,
                                  () => _assign(entry.book.key),
                                ),
                              ),
                              onTap: () => openBookDetails(context, entry.book),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
