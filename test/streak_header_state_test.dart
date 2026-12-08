import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qaabil_mobile/auth/member_session.dart';
import 'package:qaabil_mobile/services/member_api.dart';

import 'support/streak_fixture.dart';

class _Tokens implements TokenStore {
  @override
  Future<String?> read() async => 'token';
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}

void main() {
  test('header requests are coalesced and late sign-out responses cannot restore count', () async {
    var requests = 0;
    final result = Completer<http.Response>();
    final api = MemberApi(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/me')) {
          return http.Response(
            '{"user":{"id":1,"name":"Member","email":"member@example.test","age_band":"adult"}}',
            200,
          );
        }
        if (r.url.path.endsWith('/logout')) return http.Response('{}', 200);
        requests++;
        return result.future;
      }),
    );
    final session = MemberSession(api: api, store: _Tokens());
    await session.restore();
    final first = session.refreshStreak(), second = session.refreshStreak();
    expect(identical(first, second), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(requests, 1);
    await session.logout();
    result.complete(
      http.Response(jsonEncode({'data': streakFixture(current: 9)}), 200),
    );
    await first;
    expect(session.currentStreak, isNull);
    session.dispose();
    api.close();
  });
}
