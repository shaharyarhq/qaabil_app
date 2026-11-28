import 'dart:async';
import 'dart:convert';

import 'support/quiz_play_fixture.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qaabil_mobile/auth/member_session.dart';
import 'package:qaabil_mobile/screens/quiz_introduction_screen.dart';
import 'package:qaabil_mobile/services/member_api.dart';
import 'package:qaabil_mobile/models/quiz_introduction.dart';
import 'package:qaabil_mobile/theme/app_theme.dart';

class _Store implements TokenStore {
  @override
  Future<String?> read() async => 'token';
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}

Map<String, dynamic> _intro({String status = 'in_progress'}) => {
  'id': 345,
  'quiz_id': 12,
  'title': 'Real course - Chapter - Learning objective',
  'course_name': 'Real course',
  'level': 'objective',
  'question_count': 2,
  'total_marks': 3,
  'status': status,
  'resumed': true,
  'web_path': status == 'graded'
      ? '/member/quiz/345/result'
      : '/member/quiz/12/take',
  'instructions': [
    'Review answers before submitting.',
    'Timed questions keep counting once opened.',
  ],
  'earned_marks': status == 'graded' ? 2 : null,
  'percentage': status == 'graded' ? 66.67 : null,
};

http.Response _json(Map<String, dynamic> value) =>
    http.Response(jsonEncode(value), 200);

Future<MemberSession> _open(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) respond,
) async {
  tester.view.physicalSize = const Size(390, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = MemberApi(
    baseUrl: 'https://example.test/api/v1',
    client: MockClient((request) async {
      if (request.url.path.endsWith('/me')) {
        return _json({
          'user': {'id': 1, 'name': 'Member', 'email': 'member@example.test'},
        });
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
        themeMode: ThemeMode.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const QuizIntroductionScreen(quizId: 12),
      ),
    ),
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    session.dispose();
    api.close();
  });
  return session;
}

void main() {
  testWidgets(
    'Native intro retries, resumes and refreshes pending/completed status at large text',
    (tester) async {
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      final launches = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        launches.add(call.arguments['url'] as String);
        return true;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      var posts = 0, reads = 0;
      await _open(tester, (request) async {
        if (request.url.path.endsWith('/play')) {
          return _json({'data': quizPlayFixture(status: 'pending')});
        }
        if (request.url.path.endsWith('/submit')) {
          return _json({'data': quizPlayFixture(status: 'graded')});
        }
        if (request.method == 'POST') {
          expectSync(request.url.path, '/api/v1/member/quizzes/12/attempt');
          if (++posts == 1) return http.Response('{}', 503);
          return _json({'data': _intro()});
        }
        expectSync(request.url.path, '/api/v1/member/quiz-attempts/345');
        reads++;
        return _json({'data': _intro(status: 'graded')});
      });
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Retry'));
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Resume quiz'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Resume quiz'));
      await tester.pumpAndSettle();
      expect(find.text('Grading pending'), findsOneWidget);
      await tester.ensureVisible(find.text('Retry grading'));
      await tester.tap(find.text('Retry grading'));
      await tester.pumpAndSettle();
      expect(find.text('Quiz result'), findsOneWidget);
      expect(find.text('2 / 3 marks'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'View result'), findsOneWidget);
      expect(launches, isEmpty);
      expect(posts, 2);
      expect(reads, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Signing out during loading hides the private quiz response', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final session = await _open(tester, (request) async {
      if (request.url.path.endsWith('/logout')) {
        return _json({'message': 'Signed out'});
      }
      return response.future;
    });
    await tester.pump();
    expect(await session.logout(), isTrue);
    await tester.pumpAndSettle();
    response.complete(_json({'data': _intro()}));
    await tester.pumpAndSettle();
    expect(
      find.text('Real course - Chapter - Learning objective'),
      findsNothing,
    );
    expect(find.text('Email address'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Legacy fractional earned marks remain readable', () {
    final data = _intro(status: 'graded')..['earned_marks'] = 2.5;
    expect(QuizIntroduction.fromJson(data).earnedMarks, 2.5);
  });

  test('Quiz metadata rejects an external web path', () async {
    final data = _intro()..['web_path'] = 'https://unexpected.example/quiz';
    final api = MemberApi(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((_) async => _json({'data': data})),
    );
    addTearDown(api.close);
    await expectLater(api.startQuiz('token', 12), throwsA(isA<ApiException>()));
  });
}
