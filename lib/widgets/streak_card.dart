import 'package:flutter/material.dart';

import '../auth/member_session.dart';
import '../models/learning_streak.dart';
import '../screens/streak_screen.dart';
import '../theme/app_colors.dart';

class StreakCard extends StatefulWidget {
  const StreakCard({super.key});
  @override
  State<StreakCard> createState() => _StreakCardState();
}

class _StreakCardState extends State<StreakCard> with WidgetsBindingObserver {
  Future<LearningStreak>? _future;
  int? _memberId;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        SessionScope.of(context).member?.id == _memberId &&
        _memberId != null) {
      setState(() => _future = SessionScope.of(context).streak());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (_future == null || _memberId != session.member?.id) {
      _memberId = session.member?.id;
      _future = _memberId == null ? null : session.streak();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<LearningStreak>(
    future: _future,
    builder: (context, snapshot) {
      if (_memberId == null) return const SizedBox.shrink();
      final value = snapshot.data;
      final palette = AppPalette.of(context);
      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Material(
          color: palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: palette.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              await Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const StreakScreen()));
              if (context.mounted &&
                  SessionScope.of(context).member?.id == _memberId) {
                setState(() => _future = SessionScope.of(context).streak());
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.local_fire_department,
                        color: AppColors.amber,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          value == null
                              ? 'Learning streak'
                              : '${value.current}-day streak',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (value != null) ...[
                    Wrap(
                      spacing: 24,
                      runSpacing: 12,
                      children: [
                        Text('Best: ${value.longest} days'),
                        Text('${value.freezes} freezes'),
                        Text(
                          'Today: ${value.quizzesToday}/${value.dailyTarget} quizzes',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      value.completedToday
                          ? 'Daily goal complete. Keep learning!'
                          : 'Complete your daily quiz goal to keep your streak.',
                    ),
                  ] else
                    Text(
                      snapshot.hasError
                          ? 'Streak unavailable. Tap to retry.'
                          : 'Loading your streak…',
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
