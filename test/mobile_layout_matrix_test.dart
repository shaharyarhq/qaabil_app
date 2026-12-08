import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qaabil_mobile/auth/member_session.dart';
import 'package:qaabil_mobile/screens/login_screen.dart';
import 'package:qaabil_mobile/screens/password_reset_screen.dart';
import 'package:qaabil_mobile/screens/streak_screen.dart';
import 'package:qaabil_mobile/services/member_api.dart';
import 'package:qaabil_mobile/theme/app_theme.dart';
import 'package:qaabil_mobile/widgets/qaabil_app_bar.dart';
import 'package:qaabil_mobile/widgets/quiz_presentation.dart';
import 'package:qaabil_mobile/widgets/streak_header_indicator.dart';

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
  for (final width in [320.0, 390.0, 600.0, 1024.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Header, scores, streak and auth at ${width.toInt()}dp dark=$dark and 200% text',
        (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final api = MemberApi(
            baseUrl: 'https://example.test/api/v1',
            client: MockClient((r) async {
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
              return http.Response(
                jsonEncode({'data': streakFixture(current: 123)}),
                200,
              );
            }),
          );
          final session = MemberSession(api: api, store: _Tokens());
          await session.restore();
          await session.streak();
          addTearDown(() {
            session.dispose();
            api.close();
          });
          Future<void> open(Widget screen) async {
            await tester.pumpWidget(
              SessionScope(
                session: session,
                child: MaterialApp(
                  theme: AppTheme.light,
                  darkTheme: AppTheme.dark,
                  themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(2),
                      disableAnimations: true,
                    ),
                    child: child!,
                  ),
                  home: screen,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          await open(
            Scaffold(
              appBar: const QaabilAppBar(showAppearance: true),
              body: SingleChildScrollView(
                child: QuizScoreHero(
                  percentage: 99.95,
                  earned: 999.5,
                  total: 1000,
                  onRetake: () {},
                ),
              ),
            ),
          );
          expect(find.byType(StreakHeaderIndicator), findsOneWidget);
          await open(const StreakScreen());
          await tester.scrollUntilVisible(
            find.text('Save preferences'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await open(const LoginScreen());
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.widgetWithText(FilledButton, 'Sign in'),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          tester.view.resetViewInsets();
          await open(const PasswordResetScreen(email: 'member@example.test'));
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
