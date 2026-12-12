import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qaabil_mobile/auth/member_session.dart';
import 'package:qaabil_mobile/services/member_api.dart';
import 'package:qaabil_mobile/screens/member_privacy_gate.dart';
import 'package:qaabil_mobile/screens/account_deletion_screen.dart';

class _Store implements TokenStore {
  bool cleared = false;
  @override
  Future<String?> read() async => 'private-token';
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {
    cleared = true;
  }
}

void main() {
  testWidgets(
    'age gate records a neutral choice and never opens member features for a child',
    (tester) async {
      String? age;
      final api = MemberApi(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((r) async {
          if (r.url.path.endsWith('/privacy/age')) {
            final birth = Uri.splitQueryString(r.body)['date_of_birth'];
            age = birth == null ? null : 'under13';
            return http.Response('{}', 200);
          }
          return http.Response(
            jsonEncode({
              'user': {
                'id': 1,
                'name': 'Member',
                'email': 'member@example.test',
                'age_band': age,
              },
            }),
            200,
          );
        }),
      );
      final session = MemberSession(api: api, store: _Store());
      await session.restore();
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: const MaterialApp(
            home: MemberPrivacyGate(child: Text('Member features')),
          ),
        ),
      );
      await session.refreshStreak();
      expect(session.member, isNotNull);
      expect(find.text('When were you born?'), findsOneWidget);
      await tester.tap(find.text('Choose date of birth'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(age, 'under13');
      expect(find.text('Protected mode'), findsOneWidget);
      expect(find.text('Member features'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      api.close();
    },
  );
  testWidgets(
    'deletion requires confirmation and clears the signed-in session only after acceptance',
    (tester) async {
      final store = _Store();
      var requests = 0;
      final api = MemberApi(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((r) async {
          if (r.url.path.endsWith('/privacy/delete-account')) {
            requests++;
            expect(Uri.splitQueryString(r.body)['confirmation'], 'DELETE');
            return http.Response(
              '{"receipt":"demo-receipt","status":"requested"}',
              202,
            );
          }
          return http.Response(
            '{"user":{"id":1,"name":"Member","email":"member@example.test","age_band":"adult"}}',
            200,
          );
        }),
      );
      final session = MemberSession(api: api, store: store);
      await session.restore();
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: const MaterialApp(home: AccountDeletionScreen()),
        ),
      );
      expect(requests, 0);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'test-password');
      await tester.enterText(fields.at(1), 'DELETE');
      await tester.pump();
      await tester.ensureVisible(find.text('Permanently delete my account'));
      await tester.tap(find.text('Permanently delete my account'));
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(session.member, isNull);
      expect(store.cleared, isTrue);
      expect(find.text('Deletion requested'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      api.close();
    },
  );

  testWidgets(
    'teen age range opens learning without enabling external sharing',
    (tester) async {
      final api = MemberApi(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient(
          (r) async => http.Response(
            '{"user":{"id":1,"name":"Member","email":"member@example.test","age_band":"teen"}}',
            200,
          ),
        ),
      );
      final session = MemberSession(api: api, store: _Store());
      await session.restore();
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: const MaterialApp(
            home: MemberPrivacyGate(child: Text('Member learning')),
          ),
        ),
      );
      expect(find.text('Member learning'), findsOneWidget);
      expect(session.member!.canLearn, isTrue);
      expect(session.member!.canUseExternalServices, isFalse);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      api.close();
    },
  );

  test('age-restricted feature errors preserve the session', () async {
    final api = MemberApi(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/me')) {
          return http.Response(
            '{"user":{"id":1,"name":"Member","email":"member@example.test","age_band":"teen"}}',
            200,
          );
        }
        return http.Response(
          '{"message":"restricted","code":"age_restricted"}',
          403,
        );
      }),
    );
    final session = MemberSession(api: api, store: _Store());
    await session.restore();
    await expectLater(session.submissions(), throwsA(isA<ApiException>()));
    expect(session.member, isNotNull);
    session.dispose();
    api.close();
  });
}
