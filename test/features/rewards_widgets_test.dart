import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:bookquest/features/challenges/screens/progress_widgets.dart';

void main() {
  testWidgets('earned and locked badges show the actual requirements', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RewardsCards(
              achievements: [
                {
                  'code': 'first_book',
                  'title': 'First book completed',
                  'xp': 50,
                },
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Earned · +50 XP'), findsOneWidget);
    expect(find.text('Locked · +100 XP'), findsNWidgets(2));
    await tester.tap(find.text('Details').first);
    await tester.pumpAndSettle();
    expect(find.text('Complete your first book.'), findsOneWidget);
    expect(find.text('Already earned ✓'), findsOneWidget);
  });
}
