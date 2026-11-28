import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:qaabil_mobile/auth/member_session.dart';
import 'package:qaabil_mobile/screens/quiz_introduction_screen.dart';
import 'package:qaabil_mobile/services/member_api.dart';
import 'package:qaabil_mobile/theme/app_theme.dart';

// Local demo only. Uses the saved session, or optional test-build credentials.
// Never distribute a test APK built with credentials.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const quizId = int.fromEnvironment('DEMO_QUIZ_ID', defaultValue: 68);

  testWidgets('Local demo quiz introduction resumes the same real attempt', (
    tester,
  ) async {
    final api = MemberApi();
    expect(
      Uri.parse(api.baseUrl).host,
      '127.0.0.1',
      reason: 'This test must only run against the local demo backend.',
    );
    final session = MemberSession(api: api);
    try {
      await session.restore();
      if (session.member == null) {
        const email = String.fromEnvironment('TEST_EMAIL');
        const password = String.fromEnvironment('TEST_PASSWORD');
        if (email.isNotEmpty && password.isNotEmpty) {
          expect(await session.login(email, password), isTrue);
        }
      }
      expect(
        session.member,
        isNotNull,
        reason: 'Sign in to the local development app first.',
      );
      final initial = await session.startQuiz(quizId);
      expect(initial.questionCount, greaterThan(0));
      expect(initial.totalMarks, greaterThan(0));

      Future<void> open(ThemeMode mode) async {
        await tester.pumpWidget(
          SessionScope(
            session: session,
            child: MaterialApp(
              key: ValueKey(mode),
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: QuizIntroductionScreen(quizId: quizId),
            ),
          ),
        );
        for (var i = 0; i < 100; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (find.text(initial.title).evaluate().isNotEmpty) break;
        }
        expect(find.text(initial.title), findsOneWidget);
        expect(find.text('Resume quiz'), findsOneWidget);
        expect(
          find.text(
            'Your answers save as you go. Timed questions keep counting when you leave.',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }

      await open(ThemeMode.light);
      await open(ThemeMode.dark);
      final resumed = await session.startQuiz(quizId);
      expect(resumed.id, initial.id);
      expect(resumed.resumed, isTrue);
      final saved = await session.quizAttempt(initial.id);
      expect(saved.id, initial.id);
      expect(saved.status, 'in_progress');
      await tester.ensureVisible(find.text('Resume quiz'));
      await tester.tap(find.text('Resume quiz'));
      for (
        var i = 0;
        i < 100 && find.text('Select the even numbers.').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Select the even numbers.'), findsOneWidget);
      for (final choice in ['2', '4']) {
        final checkbox = find.widgetWithText(CheckboxListTile, choice);
        await tester.ensureVisible(checkbox);
        await tester.tap(checkbox);
        await tester.pump(const Duration(milliseconds: 600));
      }
      await tester.ensureVisible(find.text('Submit quiz'));
      await tester.tap(find.text('Submit quiz'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
      for (
        var i = 0;
        i < 200 && find.text('Quiz result').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Quiz result'), findsOneWidget);
      expect(find.text('100%'), findsWidgets);
      final result = await session.quizAttempt(initial.id);
      expect(result.status, 'graded');
      expect(result.earnedMarks, 2);
      expect(result.totalMarks, 2);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      api.close();
    }
  });
}
