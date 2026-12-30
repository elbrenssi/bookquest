import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../challenges/providers/activity_provider.dart';
import '../../library/providers/library_provider.dart';
import '../../books/screens/book_details_screen.dart';
import '../../books/widgets/book_tile.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final activity = context.watch<ActivityProvider>();
    final library = context.watch<LibraryProvider>();
    final summary = activity.summary;
    final completed = library.entries.where((e) => e.status == 'Completed');
    final maxSeconds = summary.history
        .take(14)
        .fold<int>(
          1,
          (n, r) => (r['seconds'] as int) > n ? r['seconds'] as int : n,
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Your reading story')),
      body: RefreshIndicator(
        onRefresh: () async {
          await library.refresh();
          await activity.refresh();
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: ListView(
              padding: const EdgeInsets.all(20),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Text(
                  'Every page counts',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _stat(context, '${summary.seconds ~/ 60}', 'Minutes read'),
                    _stat(context, '${summary.completed}', 'Books completed'),
                    _stat(context, '${summary.streak}', 'Day streak'),
                    _stat(
                      context,
                      '${summary.achievements.length}',
                      'Badges earned',
                    ),
                  ],
                ),
                if (activity.loading) const LinearProgressIndicator(),
                if (activity.error != null) Text(activity.error!),
                const SizedBox(height: 24),
                Text(
                  'Reading history',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (summary.history.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Your reading sessions will appear here after using the reader.',
                    ),
                  ),
                for (final day in summary.history.take(30))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${day['day']} · ${(day['seconds'] as int) ~/ 60}m ${(day['seconds'] as int) % 60}s',
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: ((day['seconds'] as int) / maxSeconds).clamp(
                            0,
                            1,
                          ),
                          minHeight: 8,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  'In progress',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final entry in library.entries.where(
                  (e) => e.status == 'Reading',
                ))
                  BookTile(
                    entry.book,
                    subtitle:
                        '${(entry.fraction * 100).round()}% through the ebook',
                    onTap: () => openBookDetails(context, entry.book),
                  ),
                const SizedBox(height: 24),
                Text(
                  'Completed books',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (completed.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Completed books will appear here.'),
                  ),
                for (final entry in completed)
                  BookTile(
                    entry.book,
                    onTap: () => openBookDetails(context, entry.book),
                  ),
                const SizedBox(height: 24),
                Text(
                  'Goal progress',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final goal in summary.challenges)
                  ListTile(
                    title: Text(goal['title'] as String),
                    subtitle: Text(
                      '${goal['progress']}/${goal['target']} ${goal['kind']}',
                    ),
                    trailing: goal['done'] == true
                        ? const Icon(Icons.check_circle)
                        : null,
                  ),
                TextButton(
                  onPressed: () => Navigator.pushNamed(context, '/challenges'),
                  child: const Text('View goals and achievements'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String value, String label) => SizedBox(
    width: 175,
    child: Card.filled(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: Theme.of(context).textTheme.headlineMedium),
            Text(label),
          ],
        ),
      ),
    ),
  );
}
