import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qaabil_mobile/services/quiz_answer_picker.dart';
import 'package:qaabil_mobile/services/member_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('qaabil/video_picker');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('Android document picker retains original filename and releases its private copy', () async {
    final directory = await Directory.systemTemp.createTemp(
      'qaabil-picker-test-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = await File('${directory.path}/qaabil-media-temporary.upload')
        .writeAsString('Demo answer');
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pickDocument');
      expect(call.arguments['maxBytes'], 10 * 1024 * 1024);
      return {'path': file.path, 'name': 'answer.txt'};
    });
    final selected = await QuizAnswerPicker.pick();
    expect(selected!.name, 'answer.txt');
    expect(await selected.file.readAsString(), 'Demo answer');
    await selected.release();
    expect(await file.exists(), isFalse);
  });

  test('Android picker cancellation and provider errors are handled', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    expect(await QuizAnswerPicker.pick(), isNull);
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'file_unreadable'),
    );
    await expectLater(
      QuizAnswerPicker.pick(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('Could not read'),
        ),
      ),
    );
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'file_too_large'),
    );
    await expectLater(
      QuizAnswerPicker.pick(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('10 MB'),
        ),
      ),
    );
  });
}
