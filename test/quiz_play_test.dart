import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qaabil_mobile/auth/member_session.dart';
import 'package:qaabil_mobile/screens/quiz_play_screen.dart';
import 'package:qaabil_mobile/services/member_api.dart';
import 'package:qaabil_mobile/theme/app_theme.dart';
import 'package:qaabil_mobile/widgets/quiz_presentation.dart';

import 'support/quiz_play_fixture.dart';

class _Store implements TokenStore {
  @override
  Future<String?> read() async => 'token';
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}

http.Response _json(Map<String, dynamic> data, [int status = 200]) =>
    http.Response(jsonEncode({'data': data}), status);

Future<MemberSession> _open(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) respond, {
  Size size = const Size(390, 844),
  double textScale = 1,
  ThemeMode mode = ThemeMode.dark,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = MemberApi(
    baseUrl: 'https://example.test/api/v1',
    client: MockClient((request) async {
      if (request.url.path.endsWith('/me')) {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 1,
              'name': 'Member',
              'email': 'member@example.test',
              'age_band': 'adult',
            },
          }),
          200,
        );
      }
      expectSync(request.headers['Authorization'], 'Bearer token');
      return respond(request);
    }),
  );
  final session = MemberSession(api: api, store: _Store());
  await session.restore();
  await tester.pumpWidget(
    SessionScope(
      session: session,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const QuizPlayScreen(attemptId: 345),
      ),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    session.dispose();
    api.close();
  });
  return session;
}

Future<void> _tap(WidgetTester tester, String text) async {
  Finder target = find.text(text);
  final radio = find.widgetWithText(RadioListTile<int>, text);
  final checkbox = find.widgetWithText(CheckboxListTile, text);
  if (radio.evaluate().length == 1) {
    target = radio;
  } else if (checkbox.evaluate().length == 1) {
    target = checkbox;
  } else if (find.byType(AlertDialog).evaluate().isNotEmpty) {
    target = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(text),
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  for (final spec in [
    (
      name: 'phone timer with large text',
      size: const Size(320, 844),
      scale: 2.0,
      mode: ThemeMode.dark,
      result: false,
    ),
    (
      name: 'phone result with large text',
      size: const Size(320, 844),
      scale: 2.0,
      mode: ThemeMode.light,
      result: true,
    ),
    (
      name: 'tablet result',
      size: const Size(1280, 900),
      scale: 1.0,
      mode: ThemeMode.dark,
      result: true,
    ),
  ]) {
    testWidgets('Quiz polish remains accessible on ${spec.name}', (
      tester,
    ) async {
      final q = quizQuestionFixture(
        duration: spec.result ? 0 : 5,
        expiresAt: DateTime(2026).millisecondsSinceEpoch - 1,
        answer: [2],
      );
      if (spec.result) {
        q['review'] = {
          'earned_marks': 2,
          'selected_option_ids': [2, 4],
          'correct_option_ids': [2, 4],
          'answer_text': null,
        };
      }
      await _open(
        tester,
        (_) async => _json(
          quizPlayFixture(
            status: spec.result ? 'graded' : 'in_progress',
            questions: [q],
          ),
        ),
        size: spec.size,
        textScale: spec.scale,
        mode: spec.mode,
      );
      if (spec.result) {
        expect(find.byType(QuizScoreHero), findsOneWidget);
        final retake = find.descendant(
          of: find.byType(QuizScoreHero),
          matching: find.text('Retake quiz'),
        );
        expect(retake, findsOneWidget);
        expect(tester.getRect(retake).bottom, lessThan(spec.size.height));
        await tester.ensureVisible(find.text('Download result PDF'));
      } else {
        await tester.ensureVisible(find.byType(QuizTimerPanel));
        expect(find.text('Submit quiz'), findsOneWidget);
        expect(
          tester.getRect(find.text('Submit quiz')).bottom,
          lessThanOrEqualTo(spec.size.height),
        );
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Submitting a long question returns the result score to view', (
    tester,
  ) async {
    var graded = false;
    final q = quizQuestionFixture(type: 'paragraph')
      ..['title'] = List.filled(
        14,
        'Explain why this answer is correct.',
      ).join(' ')
      ..['options'] = [];
    await _open(tester, (request) async {
      if (request.url.path.endsWith('/submit')) graded = true;
      if (graded) {
        q['review'] = {
          'earned_marks': 3,
          'answer_text': 'My explanation',
          'selected_option_ids': [],
          'correct_option_ids': [],
        };
      }
      return _json(
        quizPlayFixture(
          status: graded ? 'graded' : 'in_progress',
          questions: [q],
        ),
      );
    });
    await tester.ensureVisible(find.byType(TextFormField));
    await tester.enterText(find.byType(TextFormField), 'My explanation');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await _tap(tester, 'Submit quiz');
    await _tap(tester, 'Agree and submit');
    final hero = tester.getRect(find.byType(QuizScoreHero));
    expect(hero.top, greaterThanOrEqualTo(kToolbarHeight));
    expect(hero.top, lessThan(250));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Native checkbox saves, retries failures, submits and reviews without a browser',
    (tester) async {
      final saved = <dynamic>[];
      var writes = 0, submitted = false;
      await _open(tester, (request) async {
        if (request.url.path.endsWith('/answer')) {
          if (++writes == 1) return http.Response('{}', 503);
          saved.add(jsonDecode(request.body)['answer']);
        }
        if (request.url.path.endsWith('/submit')) {
          expectSync(saved.last, [2, 4]);
          submitted = true;
        }
        final q = quizQuestionFixture(
          answer: saved.isEmpty ? null : saved.last,
        );
        if (submitted) {
          q['review'] = {
            'earned_marks': 2,
            'selected_option_ids': [2, 4],
            'correct_option_ids': [2, 4],
            'answer_text': null,
          };
        }
        return _json(
          quizPlayFixture(
            status: submitted ? 'graded' : 'in_progress',
            questions: [q],
          ),
        );
      });
      await _tap(tester, 'View hint');
      expect(find.text('Numbers divisible by two.'), findsOneWidget);
      await _tap(tester, 'Close');
      await _tap(tester, '2');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Retry saving'), findsOneWidget);
      await _tap(tester, 'Retry saving');
      await _tap(tester, '4');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await _tap(tester, 'Submit quiz');
      await _tap(tester, 'Submit');
      expect(find.text('Quiz result'), findsOneWidget);
      expect(find.text('2 / 3 marks'), findsWidgets);
      expect(find.text('Your answer'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Native question controls support all website answer families and persist on Next',
    (tester) async {
      const types = [
        'single_choice',
        'dropdown',
        'short_answer',
        'paragraph',
        'fill_in_the_blank',
        'mcq_with_explanation',
        'blank_with_explanation',
        'file_upload',
      ];
      final answers = <int, dynamic>{};
      Map<String, dynamic> state() => quizPlayFixture(
        questions: [
          for (var i = 0; i < types.length; i++)
            quizQuestionFixture(
              id: i + 1,
              type: types[i],
              answer: answers[i + 1],
            ),
        ],
      );
      await _open(tester, (request) async {
        if (request.url.path.endsWith('/answer')) {
          final id = int.parse(
            request.url.pathSegments[request.url.pathSegments.length - 2],
          );
          answers[id] = jsonDecode(request.body)['answer'];
        }
        return _json(state());
      });
      await _tap(tester, '2');
      await _tap(tester, 'Next');
      await _tap(tester, 'Select an answer');
      await _tap(tester, '4');
      await _tap(tester, 'Next');
      for (final text in ['Short response', 'Long response', 'word']) {
        await tester.enterText(find.byType(TextFormField).first, text);
        await _tap(tester, 'Next');
      }
      await _tap(tester, '2');
      await tester.enterText(find.byType(TextFormField).first, 'My reasoning');
      await _tap(tester, 'Next');
      await tester.enterText(find.byType(TextFormField).first, 'word');
      await tester.enterText(find.byType(TextFormField).last, 'More reasoning');
      await _tap(tester, 'Next');
      expect(find.text('Upload answer (up to 10 MB)'), findsOneWidget);
      expect(find.text('Your score (0–100%)'), findsOneWidget);
      expect(answers[1], 2);
      expect(answers[2], 4);
      expect(answers[3], 'Short response');
      expect(answers[4], 'Long response');
      expect(answers[5], {'10': 'word'});
      expect(answers[6], {'selected': 2, 'explanation': 'My reasoning'});
      expect(answers[7], {
        'blanks': {'10': 'word'},
        'explanation': 'More reasoning',
      });
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Expired timer displays the server answer and disables changes', (
    tester,
  ) async {
    var starts = 0;
    await _open(tester, (request) async {
      if (request.url.path.endsWith('/start')) starts++;
      expectSync(request.url.path.endsWith('/answer'), isFalse);
      return _json(
        quizPlayFixture(
          questions: [
            quizQuestionFixture(
              duration: 5,
              expiresAt: DateTime(2026).millisecondsSinceEpoch - 1,
              answer: [2],
            ),
          ],
        ),
      );
    });
    expect(starts, 1);
    expect(find.textContaining('Time expired'), findsOneWidget);
    final fields = tester.widgetList<CheckboxListTile>(
      find.byType(CheckboxListTile),
    );
    expect(fields.every((f) => f.onChanged == null), isTrue);
    expect(fields.first.value, isTrue);
  });

  testWidgets('Sign out hides native answers even if a request finishes late', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final session = await _open(tester, (request) async {
      if (request.url.path.endsWith('/logout')) return http.Response('{}', 200);
      if (request.url.path.endsWith('/answer')) return response.future;
      return _json(quizPlayFixture());
    });
    await _tap(tester, '2');
    await tester.pump(const Duration(milliseconds: 300));
    expect(await session.logout(), isTrue);
    await tester.pumpAndSettle();
    response.complete(_json(quizPlayFixture()));
    await tester.pumpAndSettle();
    expect(find.text('Select the even numbers.'), findsNothing);
    expect(find.text('Email address'), findsOneWidget);
  });

  for (final type in ['mcq_with_explanation', 'short_answer', 'paragraph']) {
    testWidgets('$type sharing needs an explicit affirmative submit', (
      tester,
    ) async {
      var submissions = 0;
      final q = quizQuestionFixture(
        type: type,
        answer: type == 'mcq_with_explanation'
            ? {'selected': 2, 'explanation': 'My reasoning'}
            : 'My reasoning',
      );
      await _open(
        tester,
        (r) async {
          if (r.url.path.endsWith('/submit')) {
            submissions++;
            expect(jsonDecode(r.body)['ai_consent'], '1');
          }
          return _json(quizPlayFixture(questions: [q]));
        },
        size: const Size(320, 844),
        textScale: 2,
      );
      await _tap(tester, 'Submit quiz');
      expect(find.textContaining('Groq'), findsOneWidget);
      await _tap(tester, 'Keep reviewing');
      expect(submissions, 0);
      await _tap(tester, 'Submit quiz');
      await _tap(tester, 'Agree and submit');
      expect(submissions, 1);
    });
  }
}
