import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/main_navigation.dart';
import '../../../shared/widgets/depth_icon.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/action_helpers.dart';
import '../providers/books_provider.dart';
import '../widgets/book_tile.dart';
import 'book_details_screen.dart';

class BooksScreen extends StatefulWidget {
  const BooksScreen({super.key});
  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> {
  static const _categories = <(String, String, IconData, Color)>[
    ('fiction', 'Fiction', Icons.auto_stories_rounded, Color(0xFF546ED4)),
    ('fantasy', 'Fantasy', Icons.auto_awesome_rounded, Color(0xFF8061B9)),
    ('mystery', 'Mystery', Icons.search_rounded, Color(0xFF427D91)),
    ('history', 'History', Icons.account_balance_rounded, Color(0xFFA87551)),
    ('science', 'Science', Icons.science_rounded, Color(0xFF378B82)),
    ('biography', 'Biography', Icons.person_rounded, Color(0xFF9C6372)),
  ];
  final searchController = TextEditingController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final provider = context.read<BooksProvider>();
      searchController.text = provider.query;
      if (!provider.hasSearched) {
        provider.load(reset: true);
      }
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BooksProvider>();
    return Scaffold(
      resizeToAvoidBottomInset: false,
      drawer: const AppDrawer(),
      bottomNavigationBar: const MainNavigation(currentIndex: 1),
      appBar: AppBar(
        leading: const AppMenuButton(),
        title: const Text('Discover books'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: searchController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: 'Search title or author',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      tooltip: 'Search',
                      onPressed: () =>
                          provider.searchBooks(searchController.text),
                      icon: const Icon(Icons.arrow_forward),
                    ),
                  ),
                  onSubmitted: provider.searchBooks,
                ),
              ),
              SizedBox(
                height: 74,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final selected = provider.category == category.$1;
                    return SizedBox(
                      width: 145,
                      child: Card(
                        color: selected
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Theme.of(context).colorScheme.surface,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => provider.filter(
                            subject: selected ? null : category.$1,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            child: Row(
                              children: [
                                DepthIcon(
                                  category.$3,
                                  color: category.$4,
                                  size: 36,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    category.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: selected
                                          ? Theme.of(context)
                                                .colorScheme
                                                .onPrimaryContainer
                                          : Theme.of(context)
                                                .colorScheme
                                                .onSurface,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(provider.category),
                        initialValue: provider.category,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('All categories'),
                          ),
                          for (final c in [
                            'fiction',
                            'fantasy',
                            'mystery',
                            'history',
                            'science',
                            'biography',
                          ])
                            DropdownMenuItem(value: c, child: Text(c)),
                        ],
                        onChanged: (value) => provider.filter(subject: value),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Free EPUBs'),
                      selected: provider.freeOnly,
                      onSelected: (v) =>
                          provider.filter(free: v, subject: provider.category),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        provider.freeOnly
                            ? 'Project Gutenberg editions. EPUB availability is checked for each book; check local copyright rules.'
                            : 'Open Library catalogue. Not every book has a free ebook.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              if (provider.isLoading) const LinearProgressIndicator(),
              if (provider.notice != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(provider.notice!),
                ),
              if (provider.error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Text(provider.error!),
                      TextButton(
                        onPressed: () =>
                            provider.load(reset: provider.books.isEmpty),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child:
                    provider.books.isEmpty &&
                        !provider.hasMore &&
                        !provider.isLoading &&
                        provider.error == null
                    ? const EmptyState(
                        'No books found. Try another title, author, or category.',
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 220,
                              mainAxisExtent: 270,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                            ),
                        itemCount:
                            provider.books.length + (provider.hasMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == provider.books.length) {
                            return provider.hasMore
                                ? Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: OutlinedButton(
                                      onPressed: provider.isLoading
                                          ? null
                                          : () => provider.load(),
                                      child: const Text('Load more'),
                                    ),
                                  )
                                : const SizedBox(height: 20);
                          }
                          final book = provider.books[index];
                          return BookGridCard(
                            book,
                            onTap: () => openBookDetails(context, book),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
