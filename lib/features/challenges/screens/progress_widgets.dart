import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/depth_icon.dart';
import '../models/reading_summary.dart';

class ReadingWeekCard extends StatelessWidget {
  const ReadingWeekCard({super.key, required this.history});
  final List<Map<String, Object?>> history;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = List.generate(
      7,
      (index) => DateTime(now.year, now.month, now.day - (6 - index)),
    );
    final values = {
      for (final row in history)
        row['day'] as String: (row['seconds'] as num).toInt(),
    };
    final seconds = days.map((date) => values[localDay(date)] ?? 0).toList();
    final maxSeconds = seconds.fold<int>(1, (a, b) => a > b ? a : b);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final colors = Theme.of(context).colorScheme;
    const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const DepthIcon(
                  Icons.bar_chart_rounded,
                  color: Color(0xFF397E9B),
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Last 7 days',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${seconds.fold<int>(0, (a, b) => a + b) ~/ 60} minutes read',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 100,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < days.length; i++)
                    Expanded(
                      child: Semantics(
                        label:
                            '${localDay(days[i])}: ${seconds[i] ~/ 60} minutes and ${seconds[i] % 60} seconds',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: 0,
                                end: seconds[i] / maxSeconds,
                              ),
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 600),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, _) => Container(
                                width: 18,
                                height: 4 + 65 * value,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(7),
                                  gradient: LinearGradient(
                                    colors: [
                                      colors.primary,
                                      colors.primary.withValues(alpha: .65),
                                    ],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              names[days[i].weekday - 1],
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RewardsCards extends StatelessWidget {
  const RewardsCards({super.key, required this.achievements});
  final List<Map<String, Object?>> achievements;
  static const badges = <(String, String, String, int, IconData, Color)>[
    (
      'first_book',
      'First book',
      'Complete your first book.',
      50,
      Icons.auto_stories_rounded,
      Color(0xFF526DCA),
    ),
    (
      '100_minutes',
      '100 minutes',
      'Read for 100 minutes in total.',
      100,
      Icons.timer_rounded,
      Color(0xFF298B87),
    ),
    (
      'week_streak',
      'Seven-day streak',
      'Read on seven consecutive days.',
      100,
      Icons.local_fire_department_rounded,
      Color(0xFFBF7A35),
    ),
  ];
  void _details(
    BuildContext context,
    String title,
    String requirement,
    int xp,
    bool earned,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(requirement),
            const SizedBox(height: 12),
            Text('Reward: $xp XP'),
            const SizedBox(height: 8),
            Text(earned ? 'Already earned ✓' : 'Not earned yet'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final earned = achievements.map((row) => row['code']).toSet();
    final other = achievements
        .where((row) => !badges.any((badge) => badge.$1 == row['code']))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final badge in badges)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  DepthIcon(badge.$5, color: badge.$6, size: 45),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          badge.$2,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          earned.contains(badge.$1)
                              ? 'Earned · +${badge.$4} XP'
                              : 'Locked · +${badge.$4} XP',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (earned.contains(badge.$1))
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF16816B),
                    ),
                  TextButton(
                    onPressed: () => _details(
                      context,
                      badge.$2,
                      badge.$3,
                      badge.$4,
                      earned.contains(badge.$1),
                    ),
                    child: const Text('Details'),
                  ),
                ],
              ),
            ),
          ),
        if (other.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Other earned rewards',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          for (final reward in other)
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF16816B),
                ),
                title: Text(reward['title'] as String),
                subtitle: Text('+${reward['xp']} XP'),
              ),
            ),
        ],
      ],
    );
  }
}
