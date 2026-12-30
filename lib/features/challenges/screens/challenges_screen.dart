import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/main_navigation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/action_helpers.dart';
import '../providers/activity_provider.dart';
import 'progress_widgets.dart';

class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key});
  Future<void> _goal(BuildContext context, {Map<String, Object?>? goal}) async {
    final activity = context.read<ActivityProvider>();
    final title = await askText(
      context,
      goal == null ? 'New reading goal' : 'Edit reading goal',
      initial: goal?['title'] as String? ?? '',
      label: 'Goal title',
    );
    if (title == null || !context.mounted) {
      return;
    }
    final kind = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Measure your goal'),
        children: [
          for (final kind in ['books', 'minutes', 'days'])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, kind),
              child: Text(kind),
            ),
        ],
      ),
    );
    if (kind == null || !context.mounted) {
      return;
    }
    final target = await askText(
      context,
      'Target $kind',
      initial: '${goal?['target'] ?? 1}',
      number: true,
      label: 'Positive number',
    );
    if (target == null || !context.mounted) {
      return;
    }
    await perform(context, () async {
      final value = int.tryParse(target) ?? 0;
      if (goal == null) {
        await activity.repository.createGoal(
          activity.profileId,
          title,
          kind,
          value,
        );
      } else {
        await activity.repository.editGoal(
          activity.profileId,
          goal['id'] as int,
          title,
          kind,
          value,
        );
      }
      await activity.refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final activity = context.watch<ActivityProvider>();
    final summary = activity.summary;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dailyProgress = (summary.todaySeconds / (activity.dailyMinutes * 60))
        .clamp(0.0, 1.0);
    return Scaffold(
      drawer: const AppDrawer(),
      bottomNavigationBar: const MainNavigation(currentIndex: 3),
      appBar: AppBar(
        leading: const AppMenuButton(),
        title: const Text('Goals'),
      ),
      body: RefreshIndicator(
        onRefresh: activity.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  colors: [Color(0xFF233B89), Color(0xFF536FD1)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x30304489),
                    blurRadius: 16,
                    offset: Offset(0, 7),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.emoji_events_rounded,
                          color: Color(0xFFFFD982),
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'YOUR READING LEVEL',
                              style: TextStyle(
                                color: Color(0xFFCFDBFF),
                                fontSize: 10,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Level ${summary.level}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${summary.xp} XP',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  LinearProgressIndicator(
                    value: (summary.xp % 100) / 100,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF81E1DB)),
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    '100 XP per level',
                    style: TextStyle(color: Color(0xFFD5E0FF), fontSize: 12),
                  ),
                ],
              ),
            ),
            if (activity.loading) const LinearProgressIndicator(),
            if (activity.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(activity.error!),
              ),
            const SizedBox(height: 22),
            _heading(context, 'Daily reading', Icons.today_rounded),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.schedule_rounded,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Today’s goal',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${summary.streak}-day streak',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${summary.todaySeconds ~/ 60} / ${activity.dailyMinutes} min',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    LinearProgressIndicator(value: dailyProgress),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            _heading(context, 'Reading this week', Icons.insights_rounded),
            const SizedBox(height: 8),
            ReadingWeekCard(history: summary.history),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _heading(context, 'Your goals', Icons.flag_rounded),
                ),
                FilledButton.icon(
                  onPressed: () => _goal(context),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New goal'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (summary.challenges.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Icon(
                        Icons.flag_outlined,
                        color: scheme.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Create a goal to track books, minutes or reading days.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            for (final goal in summary.challenges)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              goal['done'] == true
                                  ? Icons.check_circle_rounded
                                  : Icons.flag_rounded,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  goal['title'] as String,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${goal['progress']}/${goal['target']} ${goal['kind']}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (value) async {
                              if (value == 'edit') {
                                await _goal(context, goal: goal);
                              } else if (await confirm(
                                context,
                                'Delete goal?',
                                'Earned badges and XP will remain.',
                              )) {
                                if (!context.mounted) return;
                                await perform(context, () async {
                                  await activity.repository.deleteGoal(
                                    activity.profileId,
                                    goal['id'] as int,
                                  );
                                  await activity.refresh();
                                });
                              }
                            },
                            itemBuilder: (_) => [
                              if (goal['done'] != true)
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit'),
                                ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      LinearProgressIndicator(
                        value: goal['done'] == true
                            ? 1
                            : ((goal['progress'] as int) /
                                      (goal['target'] as int))
                                  .clamp(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _heading(
                    context,
                    'Badges & rewards',
                    Icons.workspace_premium_rounded,
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.help_outline_rounded),
                  label: const Text('Points'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('How to earn points'),
                      content: const Text(
                        'Reach your daily reading goal for 20 XP once per day. Complete a personal goal for 100 XP once. Each badge shows its own reward. Every 100 XP advances your level.',
                      ),
                      actions: [
                        FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            RewardsCards(achievements: summary.achievements),
          ],
        ),
      ),
    );
  }

  Widget _heading(BuildContext context, String text, IconData icon) => Row(
    children: [
      Icon(icon, size: 21, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 9),
      Flexible(
        child: Text(
          text,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    ],
  );
}
