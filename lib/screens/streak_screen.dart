import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../auth/member_session.dart';
import '../models/learning_streak.dart';
import '../services/streak_push.dart';
import '../theme/app_colors.dart';
import '../widgets/qaabil_app_bar.dart';
import '../widgets/quiz_presentation.dart';
import '../widgets/searchable_select.dart';

class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key});
  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen>
    with WidgetsBindingObserver {
  LearningStreak? _value;
  String? _error;
  bool _loading = true, _saving = false, _email = false, _push = false;
  int? _memberId;
  int _loadVersion = 0;
  final _time = TextEditingController();
  final _zone = TextEditingController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && _memberId != null) {
      _load();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = SessionScope.of(context).member?.id;
    if (id != _memberId) {
      _memberId = id;
      _value = null;
      if (id != null) _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _time.dispose();
    _zone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_saving) return;
    final id = _memberId;
    final version = ++_loadVersion;
    try {
      final v = await SessionScope.of(context).streak();
      if (!mounted || _memberId != id || _saving || version != _loadVersion) {
        return;
      }
      setState(() {
        _value = v;
        _email = v.preferences['email_enabled'] == true;
        _push = v.preferences['push_enabled'] == true;
        _time.text = v.preferences['reminder_time'] as String;
        _zone.text = v.timezone;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted && id == _memberId && !_saving && version == _loadVersion) {
        setState(() {
          _loading = false;
          _error = 'Could not load your streak. Please retry.';
        });
      }
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(_time.text)) {
      setState(() => _error = 'Enter a reminder time such as 19:00.');
      return;
    }
    final id = _memberId;
    final wantsPush = _push;
    final preferences = {
      'email_enabled': _email ? '1' : '0',
      'push_enabled': wantsPush ? '1' : '0',
      'reminder_time': _time.text,
      'timezone': _zone.text.trim(),
    };
    _loadVersion++;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final session = SessionScope.of(context);
      if (wantsPush) await StreakPush.enable(session);
      if (!mounted || _memberId != id || session.member?.id != id) return;
      final v = await session.streak(preferences: preferences);
      if (mounted && id == _memberId) {
        setState(() {
          _value = v;
          _email = v.preferences['email_enabled'] == true;
          _push = v.preferences['push_enabled'] == true;
          _time.text = v.preferences['reminder_time'] as String;
          _zone.text = v.timezone;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Streak preferences saved')),
        );
      }
    } catch (e) {
      if (mounted && id == _memberId) {
        setState(
          () => _error = e is StreakPushException ? e.message : 'Could not save. Check your timezone and connection. Your timezone is fixed after your first quiz.',
        );
      }
    } finally {
      if (mounted && id == _memberId) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (SessionScope.of(context).member?.id != _memberId || _memberId == null) {
      return const Scaffold(
        body: Center(child: Text('Sign in to see your streak.')),
      );
    }
    final v = _value;
    return Scaffold(
      appBar: const QaabilAppBar(showAppearance: true),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 400 ? 16 : 24,
          ),
          children: [
            Text(
              'Your learning streak',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 20),
            if (_loading) const Center(child: CircularProgressIndicator()),
            if (v != null) ...[
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await SharePlus.instance.share(
                          ShareParams(
                            title: 'Qaabil streak',
                            text:
                                'I have a ${v.current}-day learning streak on Qaabil! https://qaabil.io/courses',
                          ),
                        );
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not open sharing.'),
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Share streak'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await SessionScope.of(context).openStreakPdf();
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not open streak PDF.'),
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Download PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final bytes = await SessionScope.of(context)
                            .streakPdf();
                        await SharePlus.instance.share(
                          ShareParams(
                            files: [
                              XFile.fromData(
                                bytes,
                                mimeType: 'application/pdf',
                              ),
                            ],
                            fileNameOverrides: ['qaabil-streak.pdf'],
                            text: 'My Qaabil learning streak',
                          ),
                        );
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not share streak PDF.'),
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.ios_share_outlined),
                    label: const Text('Share PDF'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],

            if (v != null) ...[
              Container(
                padding: EdgeInsets.all(
                  MediaQuery.sizeOf(context).width < 400 ? 16 : 24,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.navy, AppColors.navyDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        color: AppColors.amber,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${v.current}-day streak',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 8),
                      const Text('Small steps. Lasting progress.'),
                      const SizedBox(height: 24),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth < 280
                              ? constraints.maxWidth
                              : (constraints.maxWidth - 12) / 2;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: width,
                                child: _StreakStat(
                                  icon: Icons.emoji_events_outlined,
                                  value: '${v.longest}',
                                  label: 'Personal best · days',
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _StreakStat(
                                  icon: Icons.ac_unit_rounded,
                                  value: '${v.freezes}',
                                  label: 'Freezes available',
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              QuizPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _StreakHeading(
                      icon: Icons.task_alt_rounded,
                      title: "Today's learning goal",
                    ),
                    const SizedBox(height: 20),
                    LinearProgressIndicator(
                      value: (v.quizzesToday / v.dailyTarget).clamp(0, 1),
                      semanticsLabel: 'Daily quiz goal',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      v.completedToday
                          ? 'Daily goal complete!'
                          : 'Today: ${v.quizzesToday} / ${v.dailyTarget} completed quizzes',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Your day ends at midnight in ${v.timezone}. Unanswered submissions do not count. Quizzes count when grading finishes.',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      v.rules['freezes_enabled'] == true
                          ? 'Every ${v.rules['extra_per_freeze']} extra quizzes per day earn a Streak Freeze. You can earn up to ${v.rules['max_daily_freezes'] ?? 3} Streak Freezes per day and keep up to ${v.rules['max_freezes']} at a time. A Streak Freeze protects a missed day without breaking your streak. Lock in and do more!'
                          : 'Earning new freezes is currently disabled.',
                    ),
                    Text(
                      v.rules['allow_repeats'] == true
                          ? 'Repeat quiz attempts can count.'
                          : 'The same quiz counts only once each day.',
                    ),
                    if (v.rules['require_pass'] == true)
                      Text(
                        'Minimum qualifying score: ${v.rules['minimum_score']}%.',
                      ),
                    const Text(
                      'A freeze automatically protects a missed day without adding to your streak.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              QuizPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _StreakHeading(
                      icon: Icons.calendar_month_outlined,
                      title: 'Recent learning days',
                    ),
                    if (v.history.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text('Complete your first quiz to start.'),
                      ),
                    ...v.history.map(
                      (d) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          d['frozen'] == true || d['frozen'] == 1
                              ? Icons.ac_unit
                              : Icons.check_circle_outline,
                        ),
                        title: Text('${d['day']}'),
                        subtitle: Text(
                          d['frozen'] == true || d['frozen'] == 1
                              ? 'Protected by a freeze'
                              : '${d['quizzes']} quizzes',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              QuizPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _StreakHeading(
                      icon: Icons.notifications_active_outlined,
                      title: 'Reminder preferences',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'A little encouragement, at a time that suits you.',
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.mail_outline_rounded),
                      title: const Text('Email reminders'),
                      subtitle:
                          SessionScope.of(context)
                                  .member
                                  ?.canUseExternalServices ==
                              true
                          ? null
                          : const Text(
                              'Reminders are unavailable for your age range.',
                            ),
                      value: _email,
                      onChanged:
                          _saving ||
                              SessionScope.of(context)
                                      .member
                                      ?.canUseExternalServices !=
                                  true
                          ? null
                          : (value) => setState(() => _email = value),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.phone_android_rounded),
                      title: const Text('Mobile push reminders'),
                      subtitle: Text(
                        StreakPush.configured
                            ? 'Notification permission is requested when you save.'
                            : 'Mobile push setup is not connected yet.',
                      ),
                      value: _push,
                      onChanged:
                          _saving ||
                              SessionScope.of(context)
                                      .member
                                      ?.canUseExternalServices !=
                                  true ||
                              !StreakPush.configured
                          ? null
                          : (value) => setState(() => _push = value),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _time,
                      enabled: !_saving,
                      decoration: const InputDecoration(
                        labelText: 'Local reminder time (24-hour)',
                        hintText: '19:00',
                        prefixIcon: Icon(Icons.schedule_rounded),
                      ),
                      keyboardType: TextInputType.datetime,
                    ),
                    const SizedBox(height: 16),
                    SearchableSelectField<String>(
                      label: 'Timezone',
                      value: _zone.text,
                      options: {
                        for (final zone in v.timezoneOptions) zone: zone,
                      },
                      onChanged: _saving || v.timezoneLocked
                          ? null
                          : (zone) {
                              if (zone != null) {
                                setState(() => _zone.text = zone);
                              }
                            },
                      decoration: InputDecoration(
                        labelText: 'Timezone',
                        prefixIcon: const Icon(Icons.public_rounded),
                        helperText: v.timezoneLocked
                            ? 'Fixed after your first quiz. Contact support to change.'
                            : 'Defaults to your device timezone. Check before your first quiz.',
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.check_rounded),
                        label: Text(_saving ? 'Saving…' : 'Save preferences'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  _error!,
                  style: TextStyle(color: AppPalette.of(context).error),
                ),
              ),
            if (!_loading && v == null)
              TextButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _StreakHeading extends StatelessWidget {
  const _StreakHeading({required this.icon, required this.title});
  final IconData icon;
  final String title;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: AppPalette.of(context).accent),
      const SizedBox(width: 10),
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
    ],
  );
}

class _StreakStat extends StatelessWidget {
  const _StreakStat({
    required this.icon,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final String value, label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.10),
      border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.amber),
        const SizedBox(height: 10),
        Text(
          value,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(label),
      ],
    ),
  );
}
