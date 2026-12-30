import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/router/app_router.dart';
import '../../features/profile/providers/profile_provider.dart';

class AppMenuButton extends StatelessWidget {
  const AppMenuButton({super.key});
  @override
  Widget build(BuildContext context) => Builder(
    builder: (context) => Padding(
      padding: const EdgeInsets.all(7),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: IconButton(
          tooltip: 'Open menu',
          onPressed: () => Scaffold.of(context).openDrawer(),
          icon: const Icon(Icons.menu_rounded, size: 22),
        ),
      ),
    ),
  );
}

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});
  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>().active;
    final scheme = Theme.of(context).colorScheme;
    final navigator = Navigator.of(context);
    final current = ModalRoute.of(context)?.settings.name;
    void open(String route) {
      navigator.pop();
      if (route == current) return;
      if (route == statisticsRoute || route == profileRoute) {
        navigator.pushNamed(route);
      } else {
        navigator.pushNamedAndRemoveUntil(route, (_) => false);
      }
    }

    Widget link(IconData icon, String label, String route) {
      final selected = current == route;
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
        child: Material(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            leading: Icon(
              icon,
              size: 20,
              color: selected
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
            title: Text(
              label,
              style: TextStyle(
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
            onTap: () => open(route),
          ),
        ),
      );
    }

    Widget group(
      IconData icon,
      String title,
      List<Widget> links, {
      bool expanded = false,
    }) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: ExpansionTile(
        initiallyExpanded: expanded,
        shape: const RoundedRectangleBorder(side: BorderSide.none),
        collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
        leading: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: scheme.onPrimaryContainer, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        childrenPadding: const EdgeInsets.only(bottom: 10),
        children: links,
      ),
    );
    return Drawer(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                gradient: const LinearGradient(
                  colors: [Color(0xFF1D306B), Color(0xFF4667C4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x30304489),
                    blurRadius: 15,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.auto_stories_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'BookQuest',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close menu',
                        onPressed: () => navigator.pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    profile?.name ?? 'Your reading space',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Local profile',
                    style: TextStyle(color: Color(0xFFCEDAFF), fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'NAVIGATION',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 10,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: link(Icons.home_rounded, 'Home', homeRoute),
            ),
            group(Icons.menu_book_rounded, 'Books', [
              link(Icons.explore_outlined, 'Discover', booksRoute),
              link(Icons.auto_stories_outlined, 'My library', libraryRoute),
            ], expanded: current == booksRoute || current == libraryRoute),
            group(
              Icons.insights_rounded,
              'Your progress',
              [
                link(
                  Icons.emoji_events_outlined,
                  'Goals & challenges',
                  challengesRoute,
                ),
                link(Icons.bar_chart_rounded, 'Statistics', statisticsRoute),
              ],
              expanded:
                  current == challengesRoute || current == statisticsRoute,
            ),
            group(Icons.tune_rounded, 'Preferences', [
              link(
                Icons.person_outline_rounded,
                'Switch profile',
                profileRoute,
              ),
              link(Icons.settings_outlined, 'Settings', settingsRoute),
            ], expanded: current == settingsRoute || current == profileRoute),
          ],
        ),
      ),
    );
  }
}
