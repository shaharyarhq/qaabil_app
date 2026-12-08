import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qaabil_mobile/services/device_timezone.dart';
import 'package:qaabil_mobile/services/member_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('qaabil/timezone');
  tearDown(() {
    DeviceTimezone.current = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test('device IANA timezone reaches authenticated API requests', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => 'Europe/London');
    await DeviceTimezone.refresh();
    final api = MemberApi(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        expect(r.headers['X-Timezone'], 'Europe/London');
        return http.Response(
          '{"user":{"id":1,"name":"Member","email":"member@example.test"}}',
          200,
        );
      }),
    );
    await api.me('token');
    api.close();
  });
  test('unsupported platform does not invent a timezone', () async {
    await DeviceTimezone.refresh();
    expect(DeviceTimezone.current, isNull);
  });
}
