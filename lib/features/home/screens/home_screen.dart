import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/router/app_router.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/main_navigation.dart';
import '../../../shared/widgets/depth_icon.dart';
import '../../books/screens/book_details_screen.dart';
import '../../books/widgets/book_tile.dart';
import '../../challenges/providers/activity_provider.dart';
import '../../library/providers/library_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/home_provider.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>();
    final library = context.watch<LibraryProvider>();
    final activity = context.watch<ActivityProvider>();
    final home = context.watch<HomeProvider>();
    final progress =
        (activity.summary.todaySeconds / (activity.dailyMinutes * 60)).clamp(
          0.0,
          1.0,
        );
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final saved = library.entries.take(10).toList();
    final reading = library.entries
        .where((entry) => entry.status == 'Reading')
        .firstOrNull;
    return Scaffold(
      drawer: const AppDrawer(),
      bottomNavigationBar: const MainNavigation(currentIndex: 0),
      appBar: AppBar(
        leading: const AppMenuButton(),
        title: const Text('Home'),
        actions: [
          IconButton(
            tooltip: 'Profiles',
            onPressed: () => Navigator.pushNamed(context, profileRoute),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await library.refresh();
          await activity.refresh();
          await home.refresh();
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sidePadding = constraints.maxWidth >= 600 ? 32.0 : 16.0;
            return ListView(
              padding: EdgeInsets.fromLTRB(sidePadding, 18, sidePadding, 36),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Text(
                  'Hello, ${profile.active!.name}',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your reading, all in one place.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                _goalCard(
                  context,
                  progress,
                  activity.summary.todaySeconds ~/ 60,
                  activity.dailyMinutes,
                  activity.summary.streak,
                  reduceMotion,
                ),
                const SizedBox(height: 16),
                if (library.error != null) Text(library.error!),
                if (activity.error != null) Text(activity.error!),
                if (library.loading) const LinearProgressIndicator(),
                Row(
                  children: [
                    Expanded(
                      child: _stat(
                        context,
                        Icons.bookmark_rounded,
                        '${library.entries.length}',
                        'Saved',
                        const Color(0xFF4769D7),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stat(
                        context,
                        Icons.check_circle_rounded,
                        '${activity.summary.completed}',
                        'Finished',
                        const Color(0xFF168D8D),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stat(
                        context,
                        Icons.bolt_rounded,
                        '${activity.summary.xp}',
                        'Points',
                        const Color(0xFFBB7A27),
                      ),
                    ),
                  ],
                ),
                if (reading != null) ...[
                  const SizedBox(height: 28),
                  _sectionTitle(
                    context,
                    'Continue reading',
                    'PICK UP WHERE YOU LEFT OFF',
                  ),
                  const SizedBox(height: 10),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    elevation: 3,
                    child: InkWell(
                      onTap: () => openBookDetails(context, reading.book),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            DecoratedBox(
                              decoration: const BoxDecoration(
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x66303E64),
                                    blurRadius: 10,
                                    offset: Offset(5, 6),
                                  ),
                                ],
                              ),
                              child: BookCover(
                                reading.book,
                                width: 76,
                                height: 108,
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    reading.book.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    reading.book.author,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 12),
                                  LinearProgressIndicator(
                                    value: reading.fraction,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${(reading.fraction * 100).round()}% complete · Open book',
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: theme.colorScheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: _sectionTitle(
                        context,
                        'Your books',
                        'PICK UP A BOOK',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.pushNamed(context, libraryRoute),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: const Text('View all'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (saved.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Icon(
                            Icons.auto_stories_rounded,
                            size: 32,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text('Your saved books will appear here.'),
                          ),
                          FilledButton(
                            onPressed: () =>
                                Navigator.pushNamed(context, booksRoute),
                            child: const Text('Discover'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  SizedBox(
                    height: 270,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: saved.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final entry = saved[index];
                        return SizedBox(
                          width: 170,
                          child: BookGridCard(
                            entry.book,
                            subtitle: entry.status,
                            onTap: () => openBookDetails(context, entry.book),
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: _sectionTitle(
                        context,
                        'Discover next',
                        'RECOMMENDED FOR YOU',
                      ),
                    ),
                    IconButton(
                      tooltip: 'Reading statistics',
                      onPressed: () =>
                          Navigator.pushNamed(context, statisticsRoute),
                      icon: const Icon(Icons.bar_chart_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (home.loading) const LinearProgressIndicator(),
                if (home.error != null) ...[
                  Text(home.error!),
                  OutlinedButton.icon(
                    onPressed: home.refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry recommendations'),
                  ),
                ],
                if (home.recommendations.isNotEmpty)
                  SizedBox(
                    height: 270,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: home.recommendations.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final book = home.recommendations[index];
                        return SizedBox(
                          width: 170,
                          child: BookGridCard(
                            book,
                            onTap: () => openBookDetails(context, book),
                          ),
                        );
                      },
                    ),
                  ),
                if (!home.loading &&
                    home.error == null &&
                    home.recommendations.isEmpty)
                  const Text('Discover books to find your next read.'),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _goalCard(
    BuildContext context,
    double progress,
    int minutes,
    int goal,
    int streak,
    bool reduceMotion,
  ) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(
        colors: [Color(0xFF243D8C), Color(0xFF506FD4)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: const Color(0xFF304FAD), width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x50304489),
          blurRadius: 22,
          offset: Offset(0, 10),
        ),
        BoxShadow(
          color: Color(0x263A54A3),
          blurRadius: 3,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TODAY’S READING',
                    style: TextStyle(
                      color: Color(0xFFC8D6FF),
                      fontSize: 11,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Make time\nfor your story.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '$minutes / $goal minutes',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 9),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progress),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(
                        Color(0xFF81E1DB),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$streak-day reading streak',
                    style: const TextStyle(
                      color: Color(0xFFD5E0FF),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (constraints.maxWidth > 370) ...[
              const SizedBox(width: 14),
              _bookArtwork(reduceMotion),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _bookArtwork(bool reduceMotion) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: .92, end: 1),
    duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 650),
    curve: Curves.easeOutBack,
    builder: (context, value, child) =>
        Transform.scale(scale: value, child: child),
    child: Transform.rotate(
      angle: .12,
      child: Container(
        width: 94,
        height: 130,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: const LinearGradient(
            colors: [Color(0xFF96ECE4), Color(0xFF4AB8B5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: const Color(0xFFB0F4E9), width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x660B1C60),
              offset: Offset(8, 10),
              blurRadius: 16,
            ),
            BoxShadow(
              color: Color(0x55358D98),
              offset: Offset(4, 4),
              blurRadius: 1,
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              left: 7,
              top: 0,
              bottom: 0,
              child: Container(width: 2, color: Colors.white30),
            ),
            const Center(
              child: Icon(
                Icons.auto_stories_rounded,
                color: Color(0xFF1A666C),
                size: 46,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _sectionTitle(BuildContext context, String title, String eyebrow) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 10,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      );

  Widget _stat(
    BuildContext context,
    IconData icon,
    String value,
    String label,
    Color color,
  ) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      boxShadow: const [
        BoxShadow(
          color: Color(0x101F315B),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      children: [
        DepthIcon(icon, color: color, size: 38),
        const SizedBox(height: 7),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    ),
  );
}
