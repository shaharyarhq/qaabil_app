import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qaabil_mobile/widgets/quiz_presentation.dart';

void main() {
  Future<void> open(WidgetTester tester, {bool reduced = false}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: const Scaffold(
            body: SingleChildScrollView(
              child: QuizScoreHero(percentage: 95, earned: 19, total: 20),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'Score counts up once, reaches final value and remains stable on rebuild',
    (tester) async {
      await open(tester);
      expect(find.text('0%'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('95%'), findsNothing);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('95%'), findsOneWidget);
      await tester.pumpAndSettle();
      await open(tester);
      expect(find.text('95%'), findsOneWidget);
      await tester.tap(find.byTooltip('Mute result sound'));
      await tester.pump();
      expect(find.byTooltip('Enable result sound'), findsOneWidget);
    },
  );
  testWidgets('Reduced motion shows final score immediately without confetti', (
    tester,
  ) async {
    await open(tester, reduced: true);
    expect(find.text('95%'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpAndSettle();
  });
}
