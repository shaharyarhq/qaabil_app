// FCM HTTP v1 uses registration tokens; keep the supported token API until
// the backend migrates to Firebase Installation-ID delivery.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../auth/member_session.dart';

class StreakPushException implements Exception {
  const StreakPushException(this.message);
  final String message;
}

/// Firebase client options are public project identifiers. Never put a server
/// service-account credential in the mobile app or its build defines.
class StreakPush {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _sender = String.fromEnvironment('FIREBASE_SENDER_ID');
  static bool get configured =>
      _apiKey.isNotEmpty &&
      _appId.isNotEmpty &&
      _project.isNotEmpty &&
      _sender.isNotEmpty &&
      (Platform.isAndroid || Platform.isIOS);
  static Future<void>? _initializing;
  static Future<void> _initialize() async {
    final running = _initializing;
    if (running != null) return running;
    final task = _start();
    _initializing = task;
    try {
      await task;
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  static Future<void> _start() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: _apiKey,
          appId: _appId,
          projectId: _project,
          messagingSenderId: _sender,
        ),
      );
    }
    if (Firebase.app().options.projectId != _project) {
      throw const StreakPushException(
        'The notification project does not match this app build.',
      );
    }
    await FirebaseMessaging.instance.setAutoInitEnabled(false);
  }

  static Future<void> _waitForAppleRegistration() async {
    if (!Platform.isIOS) return;
    for (var attempt = 0; attempt < 20; attempt++) {
      if (await FirebaseMessaging.instance.getAPNSToken() != null) return;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    throw const StreakPushException(
      'Apple notification registration is not ready yet. Please try again shortly.',
    );
  }

  static Future<void> disableOnDevice({
    required bool Function() stillSignedOut,
  }) async {
    if (!configured || Firebase.apps.isEmpty) return;
    try {
      await FirebaseMessaging.instance.setAutoInitEnabled(false);
      if (stillSignedOut()) await FirebaseMessaging.instance.deleteToken();
    } catch (_) {
      /* Server registration was revoked independently. */
    }
  }

  static Future<void> enable(MemberSession session) async {
    if (session.member?.ageBand != 'adult') {
      throw const StreakPushException(
        'Mobile push is unavailable in protected mode.',
      );
    }
    if (!configured) {
      throw const StreakPushException(
        'Mobile push setup is not connected yet. Email reminders are available.',
      );
    }
    try {
      await _initialize();
      final permission = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (permission.authorizationStatus != AuthorizationStatus.authorized &&
          permission.authorizationStatus != AuthorizationStatus.provisional) {
        throw const StreakPushException(
          'Notifications are disabled. Allow Qaabil notifications in your device settings.',
        );
      }
      await _waitForAppleRegistration();
      await FirebaseMessaging.instance.setAutoInitEnabled(true);
      final token = await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 15),
      );
      if (token == null) {
        throw const StreakPushException(
          'The device could not register for notifications. Try again.',
        );
      }
      await session.registerStreakDevice(
        token,
        Platform.isIOS ? 'ios' : 'android',
      );
    } on StreakPushException {
      rethrow;
    } catch (_) {
      throw const StreakPushException(
        'Push registration is unavailable. Check the device connection and try again.',
      );
    }
  }

  static Future<void> sync(MemberSession session, {String? token}) async {
    if (!configured || session.member?.ageBand != 'adult') return;
    try {
      final memberId = session.member!.id;
      final value = await session.streak();
      if (value.preferences['push_enabled'] != true ||
          session.member?.id != memberId) {
        return;
      }
      await _initialize();
      final permission = await FirebaseMessaging.instance
          .getNotificationSettings();
      if (permission.authorizationStatus != AuthorizationStatus.authorized &&
          permission.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }
      await _waitForAppleRegistration();
      await FirebaseMessaging.instance.setAutoInitEnabled(true);
      final registration = token ?? await FirebaseMessaging.instance.getToken();
      if (registration != null && session.member?.id == memberId) {
        await session.registerStreakDevice(
          registration,
          Platform.isIOS ? 'ios' : 'android',
        );
      }
    } catch (_) {
      /* Optional reminders never prevent login or learning. */
    }
  }

  static Future<List<StreamSubscription<dynamic>>> listen(
    MemberSession session, {
    required void Function() onOpen,
    required void Function(String) onForeground,
  }) async {
    if (!configured || session.member?.ageBand != 'adult') return [];
    try {
      await _initialize();
      final subscriptions = <StreamSubscription<dynamic>>[
        FirebaseMessaging.instance.onTokenRefresh.listen(
          (token) => unawaited(sync(session, token: token)),
          onError: (_) {},
        ),
        FirebaseMessaging.onMessageOpenedApp.listen((message) {
          if (message.data['screen'] == 'streak') onOpen();
        }),
        FirebaseMessaging.onMessage.listen((message) {
          if (message.data['screen'] == 'streak') {
            onForeground(
              message.notification?.body ?? 'Your learning streak is waiting.',
            );
          }
        }),
      ];
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial?.data['screen'] == 'streak') onOpen();
      return subscriptions;
    } catch (_) {
      return [];
    }
  }
}
