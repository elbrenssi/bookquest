import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqlite;

import '../core/database/app_database.dart';
import '../core/theme/app_theme.dart';
import '../features/books/providers/books_provider.dart';
import '../features/books/repositories/books_repository.dart';
import '../features/books/services/books_api_service.dart';
import '../features/profile/providers/profile_provider.dart';
import '../features/profile/repositories/profile_repository.dart';
import '../features/library/providers/library_provider.dart';
import '../features/library/repositories/library_repository.dart';
import '../features/reader/repositories/reader_repository.dart';
import '../features/reader/services/ebook_storage.dart';
import '../features/challenges/providers/activity_provider.dart';
import '../features/challenges/repositories/activity_repository.dart';
import '../features/home/providers/home_provider.dart';
import 'router/app_router.dart';

class BookQuestApp extends StatefulWidget {
  const BookQuestApp({super.key, this.database});
  final AppDatabase? database;
  @override
  State<BookQuestApp> createState() => _BookQuestAppState();
}

class _BookQuestAppState extends State<BookQuestApp> {
  AppDatabase? _store;
  ProfileProvider? _profiles;
  late Future<void> _ready;
  @override
  void initState() {
    super.initState();
    _ready = _initialize();
  }

  Future<void> _initialize() async {
    _store ??=
        widget.database ??
        AppDatabase(
          sqlite.databaseFactory,
          path.join(await sqlite.getDatabasesPath(), 'bookquest.db'),
        );
    _profiles ??= ProfileProvider(ProfileRepository(_store!));
    await _profiles!.initialize();
  }

  @override
  void dispose() {
    _profiles?.dispose();
    _store?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _ready,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done ||
          snapshot.hasError) {
        return MaterialApp(
          theme: appTheme,
          home: Scaffold(
            body: Center(
              child: snapshot.hasError
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Could not open local storage. Your data has been kept.',
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => _ready = _initialize()),
                          child: const Text('Retry'),
                        ),
                      ],
                    )
                  : const CircularProgressIndicator(),
            ),
          ),
        );
      }
      return MultiProvider(
        providers: [
          Provider.value(value: _store!),
          ChangeNotifierProvider.value(value: _profiles!),
          Provider(create: (_) => LibraryRepository(_store!)),
          Provider(create: (_) => ReaderRepository(_store!)),
          Provider(create: (_) => ActivityRepository(_store!)),
          Provider(
            create: (context) => EbookStorage(
              context.read<ReaderRepository>(),
              directory: getApplicationSupportDirectory,
            ),
            dispose: (_, value) => value.close(),
          ),
        ],
        child: Consumer<ProfileProvider>(
          builder: (context, profiles, _) => _ProfileWorkspace(
            key: ValueKey(profiles.active?.id),
            profiles: profiles,
          ),
        ),
      );
    },
  );
}

class _ProfileWorkspace extends StatelessWidget {
  const _ProfileWorkspace({super.key, required this.profiles});
  final ProfileProvider profiles;
  @override
  Widget build(BuildContext context) {
    final id = profiles.active?.id;
    final app = MaterialApp(
      title: 'BookQuest',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      darkTheme: darkAppTheme,
      themeMode: switch (profiles.preferences['theme']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      initialRoute: homeRoute,
      routes: appRoutes,
    );
    if (id == null) {
      return app;
    }
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => BooksProvider(BooksRepository(BooksApiService())),
        ),
        ChangeNotifierProvider(
          create: (context) => HomeProvider(
            context.read<BooksProvider>().repository,
            context.read<LibraryRepository>(),
            id,
          )..refresh(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              LibraryProvider(context.read<LibraryRepository>(), id)..refresh(),
        ),
        ChangeNotifierProvider(
          create: (context) => ActivityProvider(
            context.read<ActivityRepository>(),
            id,
            int.tryParse(profiles.preferences['daily_minutes'] ?? '15') ?? 15,
          )..refresh(),
        ),
      ],
      child: app,
    );
  }
}
