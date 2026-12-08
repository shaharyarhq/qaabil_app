import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth/member_session.dart';
import 'screens/main_screen.dart';
import 'screens/member_privacy_gate.dart';
import 'services/member_api.dart';
import 'services/device_timezone.dart';
import 'theme/app_theme.dart';
import 'theme/app_appearance.dart';
import 'services/note_files.dart';
import 'services/streak_push.dart';
import 'screens/streak_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DeviceTimezone.refresh();
  try {
    await NoteFiles.clearPreviousFiles();
  } catch (_) {
    /* OS can also clear temporary cache. */
  }
  const storage = FlutterSecureStorage();
  const appearanceKey = 'qaabil_appearance';
  var mode = ThemeMode.system;
  try {
    final saved = await storage.read(key: appearanceKey);
    mode = ThemeMode.values.firstWhere(
      (mode) => mode.name == saved,
      orElse: () => ThemeMode.system,
    );
  } catch (_) {
    // Use the system setting when local preferences are unavailable.
  }
  runApp(
    QaabilApp(
      initialThemeMode: mode,
      saveThemeMode: (mode) =>
          storage.write(key: appearanceKey, value: mode.name),
    ),
  );
}

class QaabilApp extends StatefulWidget {
  const QaabilApp({
    super.key,
    this.session,
    this.initialThemeMode = ThemeMode.system,
    this.saveThemeMode,
  });
  final MemberSession? session;
  final ThemeMode initialThemeMode;
  final Future<void> Function(ThemeMode)? saveThemeMode;

  @override
  State<QaabilApp> createState() => _QaabilAppState();
}

class _QaabilAppState extends State<QaabilApp> with WidgetsBindingObserver {
  late final MemberSession _session;
  late ThemeMode _themeMode = widget.initialThemeMode;
  Future<void> _themeSave = Future.value();
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  List<StreamSubscription<dynamic>> _pushSubscriptions = [];
  String? _pushMemberId;
  int _pushGeneration = 0;
  void _sessionChanged() {
    final id = _session.member == null
        ? null
        : '${_session.member!.id}:${_session.member!.ageBand}';
    if (id != _pushMemberId) {
      _pushMemberId = id;
      if (_session.member != null && !_session.member!.canLearn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              _session.member != null &&
              !_session.member!.canLearn) {
            _navigator.currentState?.popUntil((route) => route.isFirst);
          }
        });
      }
      unawaited(_listenForPush());
      if (id == null) {
        unawaited(
          StreakPush.disableOnDevice(
            stillSignedOut: () => _session.member == null,
          ),
        );
      }
      if (id != null) {
        unawaited(StreakPush.sync(_session));
        unawaited(_session.refreshStreak());
      }
    }
  }

  Future<void> _listenForPush() async {
    final generation = ++_pushGeneration;
    final previous = _pushSubscriptions;
    _pushSubscriptions = [];
    for (final subscription in previous) {
      await subscription.cancel();
    }
    final subscriptions = await StreakPush.listen(
      _session,
      onOpen: () => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _session.member?.ageBand == 'adult') {
          _navigator.currentState?.push(
            MaterialPageRoute(builder: (_) => const StreakScreen()),
          );
        }
      }),
      onForeground: (message) {
        if (mounted && _session.member != null) {
          _messenger.currentState?.showSnackBar(
            SnackBar(
              content: Text(message),
              action: SnackBarAction(
                label: 'View streak',
                onPressed: () => _navigator.currentState?.push(
                  MaterialPageRoute(builder: (_) => const StreakScreen()),
                ),
              ),
            ),
          );
        }
      },
    );
    if (mounted && generation == _pushGeneration) {
      _pushSubscriptions = subscriptions;
    } else {
      for (final subscription in subscriptions) {
        unawaited(subscription.cancel());
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_session.refreshStreak());
  }

  void _changeTheme(ThemeMode mode) {
    if (mode == _themeMode) return;
    setState(() => _themeMode = mode);
    final save = widget.saveThemeMode;
    if (save != null) {
      _themeSave = _themeSave.then((_) async {
        try {
          await save(mode);
        } catch (_) {
          // The selection still applies for the current app session.
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session = widget.session ?? MemberSession(api: MemberApi());
    _session.addListener(_sessionChanged);
    unawaited(_listenForPush());
    _session.restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_sessionChanged);
    for (final subscription in _pushSubscriptions) {
      unawaited(subscription.cancel());
    }
    if (widget.session == null) {
      _session.api.close();
      _session.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      session: _session,
      child: AppAppearance(
        mode: _themeMode,
        onChanged: _changeTheme,
        child: MaterialApp(
          title: 'Qaabil',
          navigatorKey: _navigator,
          scaffoldMessengerKey: _messenger,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: _themeMode,
          home: const MemberPrivacyGate(child: MainScreen()),
        ),
      ),
    );
  }
}
