import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qaabil_mobile/auth/member_session.dart';
import 'package:qaabil_mobile/models/quiz_play.dart';
import 'package:qaabil_mobile/screens/quiz_play_screen.dart';
import 'package:qaabil_mobile/services/member_api.dart';
import 'package:qaabil_mobile/theme/app_theme.dart';

// Only use the isolated local fixtures described in PROJECT_CONTEXT.md.
// Android's actual document picker must select qaabil-device-answer.txt when
// DEVICE_PICKER_WAIT appears; it is deliberately not mocked by this test.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const allTypesId = int.fromEnvironment('ALL_TYPES_QUIZ_ID');
  const timerId = int.fromEnvironment('TIMER_QUIZ_ID');

  Future<void> waitFor(
    WidgetTester tester,
    Finder finder, {
    int seconds = 30,
  }) async {
    for (var i = 0; i < seconds * 5 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(finder, findsWidgets);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<MemberSession> session() async {
    final api = MemberApi();
    expect(Uri.parse(api.baseUrl).host, '127.0.0.1');
    final member = MemberSession(api: api);
    await member.restore();
    if (member.member == null) {
      const email = String.fromEnvironment('TEST_EMAIL');
      const password = String.fromEnvironment('TEST_PASSWORD');
      if (email.isNotEmpty && password.isNotEmpty) {
        expect(
          await member.login(email, password),
          isTrue,
          reason: member.error,
        );
      }
    }
    expect(
      member.member,
      isNotNull,
      reason: 'Sign in to the local development app first.',
    );
    return member;
  }

  Future<void> open(
    WidgetTester tester,
    MemberSession member,
    int attempt, {
    ThemeMode mode = ThemeMode.light,
  }) async {
    await tester.pumpWidget(
      SessionScope(
        session: member,
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: mode,
          home: QuizPlayScreen(attemptId: attempt),
        ),
      ),
    );
    await waitFor(tester, find.text('Submit quiz'));
  }

  Future<QuizPlay> saved(
    WidgetTester tester,
    MemberSession member,
    int attempt,
    int question,
    bool Function(QuizQuestion) predicate,
  ) async {
    QuizPlay? latest;
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(seconds: 1));
      if (i % 3 != 0) continue;
      latest = await member.playQuiz(attempt);
      if (predicate(latest.questions.firstWhere((q) => q.id == question))) {
        return latest;
      }
    }
    fail('Question $question did not persist the expected device answer.');
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (!const bool.fromEnvironment('CAPTURE_SCREENSHOTS')) return;
    await binding.convertFlutterSurfaceToImage();
    await tester.pump(const Duration(milliseconds: 500));
    final bytes = await binding.takeScreenshot(name);
    final directory = await getTemporaryDirectory();
    await File('${directory.path}/$name.png').writeAsBytes(bytes, flush: true);
  }

  testWidgets(
    'Live native attempt: all nine types, real picker, real AI, result review',
    (tester) async {
      expect(allTypesId, greaterThan(0));
      final member = await session();
      try {
        final initial = await member.startQuiz(allTypesId);
        final play = await member.playQuiz(initial.id);
        expect(play.questions.length, 9);
        expect(
          play.questions.every((q) => q.title.startsWith('Device ')),
          isTrue,
        );
        debugPrint('DEVICE_ALL_TYPES_ATTEMPT=${initial.id}');
        await open(tester, member, initial.id);
        for (var i = 0; i < play.questions.length; i++) {
          final q = play.questions[i];
          await waitFor(tester, find.text(q.title));
          debugPrint('DEVICE_ANSWER_TYPE=${q.type}');
          switch (q.type) {
            case 'single_choice':
              await tap(tester, find.widgetWithText(RadioListTile<int>, '4'));
              break;
            case 'dropdown':
              await tap(tester, find.byTooltip('Choose your answer'));
              await tap(
                tester,
                find.descendant(
                  of: find.byType(AlertDialog),
                  matching: find.widgetWithText(ListTile, '4'),
                ),
              );
              break;
            case 'multiple_choice':
              for (final choice in ['2', '4']) {
                final field = find.widgetWithText(CheckboxListTile, choice);
                if (tester.widget<CheckboxListTile>(field).value != true) {
                  await tap(tester, field);
                }
              }
              break;
            case 'short_answer':
              await tester.enterText(find.byType(TextFormField).first, 'Paris');
              break;
            case 'paragraph':
              await tester.enterText(
                find.byType(TextFormField).first,
                '2 is even because it is divisible by 2 with no remainder.',
              );
              break;
            case 'fill_in_the_blank':
              await tester.enterText(find.byType(TextFormField).first, 'Paris');
              break;
            case 'mcq_with_explanation':
              await tap(tester, find.widgetWithText(RadioListTile<int>, '4'));
              await tester.enterText(
                find.byType(TextFormField).first,
                'Adding two and two gives four, because two pairs contain four objects.',
              );
              break;
            case 'blank_with_explanation':
              await tester.enterText(find.byType(TextFormField).first, '4');
              await tester.enterText(
                find.byType(TextFormField).last,
                'Adding two and two gives four, because two pairs contain four objects.',
              );
              break;
            case 'file_upload':
              await tap(tester, find.text('Reveal suggested answer'));
              expect(find.text('device-suggested-answer.txt'), findsOneWidget);
              await tap(tester, find.text('Close'));
              for (var retry = 0; retry < 3; retry++) {
                debugPrint('DEVICE_PICKER_WAIT_$retry');
                await tap(tester, find.text('Upload answer (up to 10 MB)'));
                for (var wait = 0; wait < 180; wait++) {
                  await tester.pump(const Duration(milliseconds: 500));
                  if (find
                          .text('qaabil-device-answer.txt')
                          .evaluate()
                          .isNotEmpty ||
                      find
                          .textContaining(
                            'Could not read the selected document',
                          )
                          .evaluate()
                          .isNotEmpty) {
                    break;
                  }
                }
                if (find.text('qaabil-device-answer.txt').evaluate().isNotEmpty) {
                  break;
                }
              }
              await waitFor(tester, find.text('qaabil-device-answer.txt'));
              await tester.enterText(find.byType(TextFormField).first, '100');
              break;
            default:
              fail('Unexpected type ${q.type}');
          }
          final latest = await saved(tester, member, initial.id, q.id, (
            question,
          ) {
            if (q.type == 'file_upload') {
              return question.selfMark == 100 && question.uploads.isNotEmpty;
            }
            return question.answer != null &&
                jsonEncode(question.answer) != '[]';
          });
          expect(
            latest.questions
                .firstWhere((question) => question.id == q.id)
                .title,
            q.title,
          );
          if (i < play.questions.length - 1) {
            await tap(tester, find.widgetWithText(FilledButton, 'Next'));
          }
        }
        await tap(tester, find.text('Submit quiz'));
        await tap(tester, find.widgetWithText(FilledButton, 'Submit'));
        for (var retry = 0; retry < 3; retry++) {
          for (var i = 0; i < 300; i++) {
            await tester.pump(const Duration(milliseconds: 300));
            if (find.text('Quiz result').evaluate().isNotEmpty ||
                find.text('Retry grading').evaluate().isNotEmpty) {
              break;
            }
          }
          if (find.text('Quiz result').evaluate().isNotEmpty) break;
          await tap(tester, find.text('Retry grading'));
        }
        await waitFor(tester, find.text('Quiz result'));
        final result = await member.playQuiz(initial.id);
        expect(result.graded, isTrue);
        expect(result.questions.length, 9);
        expect(result.earnedMarks, greaterThanOrEqualTo(18));
        expect(
          result.questions
              .where(
                (q) => {
                  'short_answer',
                  'paragraph',
                  'mcq_with_explanation',
                  'blank_with_explanation',
                }.contains(q.type),
              )
              .every(
                (q) => (q.review?['feedback'] as String? ?? '').isNotEmpty,
              ),
          isTrue,
        );
        debugPrint(
          'DEVICE_ALL_TYPES_RESULT=${result.id}:${result.earnedMarks}/${result.totalMarks}',
        );
        // Return the result heading to view for the device screenshot.
        await tester.ensureVisible(find.text('Quiz result'));
        await tester.pump(const Duration(milliseconds: 300));
        await capture(tester, 'qaabil-all-types-result');
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        member.dispose();
        member.api.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  testWidgets(
    'Live native timer: switching, reopen, expiration, late edit rejection',
    (tester) async {
      expect(timerId, greaterThan(0));
      final member = await session();
      try {
        final initial = await member.startQuiz(timerId);
        final original = await member.playQuiz(initial.id);
        final timedIndex = original.questions.indexWhere(
          (q) => q.durationSeconds > 0,
        );
        final untimedIndex = 1 - timedIndex;
        expect(timedIndex, isNonNegative);
        debugPrint('DEVICE_TIMER_ATTEMPT=${initial.id}');
        await open(tester, member, initial.id, mode: ThemeMode.dark);
        if (timedIndex != 0) {
          await tap(
            tester,
            find.widgetWithText(OutlinedButton, '${timedIndex + 1}'),
          );
        }
        await waitFor(tester, find.text(original.questions[timedIndex].title));
        await tap(tester, find.widgetWithText(RadioListTile<int>, '5'));
        final first = await saved(
          tester,
          member,
          initial.id,
          original.questions[timedIndex].id,
          (q) => q.answer != null,
        );
        final timed = first.questions[timedIndex];
        final deadline = timed.expiresAt!;
        await tap(
          tester,
          find.widgetWithText(OutlinedButton, '${untimedIndex + 1}'),
        );
        await tap(tester, find.widgetWithText(RadioListTile<int>, '4'));
        await saved(
          tester,
          member,
          initial.id,
          original.questions[untimedIndex].id,
          (q) => q.answer != null,
        );
        // Destroy/reopen the native screen; the same server deadline must remain.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 500));
        await open(tester, member, initial.id, mode: ThemeMode.dark);
        if (timedIndex != 0) {
          await tap(
            tester,
            find.widgetWithText(OutlinedButton, '${timedIndex + 1}'),
          );
        }
        final resumed = await member.playQuiz(initial.id);
        expect(resumed.questions[timedIndex].expiresAt, deadline);
        final remaining = deadline - resumed.serverTime;
        if (remaining > 0) {
          await tester.pump(Duration(milliseconds: remaining + 1000));
        }
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.textContaining('Time expired'), findsOneWidget);
        final fields = tester.widgetList<RadioListTile<int>>(
          find.byType(RadioListTile<int>),
        );
        expect(fields.every((field) => field.enabled == false), isTrue);
        final correct = timed.options.entries
            .firstWhere((e) => e.value == '4')
            .key;
        final late = await member.saveQuizAnswer(
          initial.id,
          timed.id,
          correct,
          null,
        );
        expect(late.questions[timedIndex].answer, timed.answer);
        expect(late.questions[timedIndex].expiresAt, deadline);
        await tap(tester, find.text('Submit quiz'));
        await tap(tester, find.widgetWithText(FilledButton, 'Submit'));
        await waitFor(tester, find.text('Quiz result'));
        final result = await member.playQuiz(initial.id);
        expect(result.earnedMarks, 2);
        expect(result.totalMarks, 4);
        debugPrint(
          'DEVICE_TIMER_RESULT=${result.id}:${result.earnedMarks}/${result.totalMarks}',
        );
        await tester.ensureVisible(find.text('Quiz result'));
        await capture(tester, 'qaabil-timer-result');
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        member.dispose();
        member.api.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
