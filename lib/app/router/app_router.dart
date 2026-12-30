import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../features/home/screens/home_screen.dart';
import '../../features/books/screens/books_screen.dart';
import '../../features/library/screens/library_screen.dart';
import '../../features/profile/providers/profile_provider.dart';
import '../../features/profile/screens/profiles_screen.dart';
import '../../features/profile/screens/settings_screen.dart';
import '../../features/challenges/screens/challenges_screen.dart';
import '../../features/statistics/screens/statistics_screen.dart';

const homeRoute = '/';
const booksRoute = '/books';
const libraryRoute = '/library';
const profileRoute = '/profile';
const challengesRoute = '/challenges';
const statisticsRoute = '/statistics';
const settingsRoute = '/settings';

Widget _guard(BuildContext context, Widget screen) {
  final profiles = context.watch<ProfileProvider>();
  return profiles.active == null || profiles.error != null
      ? const ProfilesScreen()
      : screen;
}

final Map<String, WidgetBuilder> appRoutes = {
  homeRoute: (context) => _guard(context, const HomeScreen(title: 'BookQuest')),
  booksRoute: (context) => _guard(context, const BooksScreen()),
  libraryRoute: (context) => _guard(context, const LibraryScreen()),
  profileRoute: (_) => const ProfilesScreen(),
  challengesRoute: (context) => _guard(context, const ChallengesScreen()),
  statisticsRoute: (context) => _guard(context, const StatisticsScreen()),
  settingsRoute: (context) => _guard(context, const SettingsScreen()),
};
