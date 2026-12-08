import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qaabil_mobile/auth/member_session.dart';
import 'package:qaabil_mobile/screens/streak_screen.dart';
import 'package:qaabil_mobile/services/member_api.dart';

import 'support/streak_fixture.dart';

import 'package:qaabil_mobile/widgets/searchable_select.dart';

class _Tokens implements TokenStore {
  @override
  Future<String?> read() async => 'token';
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}

void main() {
  testWidgets(
    'Streak goal, opt-in preferences, validation and locked timezone work at large text',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Map<String, String>? saved;
      final api = MemberApi(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((r) async {
          expect(r.headers['Authorization'], 'Bearer token');
          if (r.url.path.endsWith('/me')) {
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
          if (r.method == 'POST') saved = r.bodyFields;
          return http.Response(
            jsonEncode({'data': streakFixture(locked: true)}),
            200,
          );
        }),
      );
      final session = MemberSession(api: api, store: _Tokens());
      await session.restore();
      addTearDown(() {
        session.dispose();
        api.close();
      });
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const StreakScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2-day streak'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Email reminders'), 400);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Email reminders'));
      await tester.pumpAndSettle();
      final zone = find.byType(SearchableSelectField<String>);
      expect(tester.widget<SearchableSelectField<String>>(zone).enabled, false);
      await tester.ensureVisible(find.text('Save preferences'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save preferences'));
      await tester.pumpAndSettle();
      expect(saved?['email_enabled'], '1');
      expect(saved?['push_enabled'], '0');
      expect(saved?['reminder_time'], '19:00');
      expect(find.text('Streak preferences saved'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Returning from notification permission cannot refresh over an in-flight preference save',
    (tester) async {
      var reads = 0;
      final pending = Completer<http.Response>();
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
          if (request.method == 'POST') return pending.future;
          reads++;
          return http.Response(jsonEncode({'data': streakFixture()}), 200);
        }),
      );
      final session = MemberSession(api: api, store: _Tokens());
      await session.restore();
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: const MaterialApp(home: StreakScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Save preferences'), 350);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save preferences'));
      await tester.pump();
      expect(find.text('Saving…'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(reads, 1);
      pending.complete(
        http.Response(jsonEncode({'data': streakFixture()}), 200),
      );
      await tester.pumpAndSettle();
      expect(find.text('Streak preferences saved'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      api.close();
    },
  );
}
