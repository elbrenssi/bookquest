import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bookquest/app/app.dart';
import 'package:bookquest/core/database/app_database.dart';

void main() {
  testWidgets('local profile onboarding is clear and usable', (tester) async {
    sqfliteFfiInit();
    final store = AppDatabase(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    await tester.pumpWidget(BookQuestApp(database: store));
    await tester.runAsync(() async {
      await store.database;
    });
    await tester.pumpAndSettle();
    expect(find.text('Local profiles'), findsOneWidget);
    expect(find.text('Create profile'), findsOneWidget);
    expect(find.text('Open saved profile'), findsOneWidget);
    await tester.tap(find.text('Open saved profile'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.text('No saved profiles on this device'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Reader');
    await tester.tap(find.text('Save'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(find.text('Hello, Reader'), findsOneWidget);
    expect(find.text('My library'), findsOneWidget);
    await tester.ensureVisible(find.text('My library'));
    await tester.tap(find.text('My library'));
    await tester.pumpAndSettle();
    expect(find.text('No books here yet.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
