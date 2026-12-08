import 'package:flutter/material.dart';

import '../auth/member_session.dart';
import '../models/quiz_introduction.dart';
import '../services/member_api.dart';
import '../theme/app_colors.dart';
import '../widgets/qaabil_app_bar.dart';
import '../widgets/quiz_presentation.dart';
import 'login_screen.dart';
import 'quiz_play_screen.dart';

class QuizIntroductionScreen extends StatefulWidget {
  const QuizIntroductionScreen({super.key, required this.quizId});
  final int quizId;

  @override
  State<QuizIntroductionScreen> createState() => _QuizIntroductionScreenState();
}

class _QuizIntroductionScreenState extends State<QuizIntroductionScreen> {
  Future<QuizIntroduction>? _future;
  QuizIntroduction? _loaded;
  int? _memberId;
  int _requestVersion = 0;
  bool _opening = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = SessionScope.of(context).member?.id;
    if (id != _memberId || _future == null) {
      _memberId = id;
      _loaded = null;
      _future = id == null ? null : _fetch();
    }
  }

  Future<QuizIntroduction> _fetch({int? attemptId}) async {
    final version = ++_requestVersion;
    final session = SessionScope.of(context);
    final memberId = session.member?.id;
    final intro = await (attemptId == null
        ? session.startQuiz(widget.quizId)
        : session.quizAttempt(attemptId));
    if (mounted &&
        version == _requestVersion &&
        memberId == session.member?.id) {
      _loaded = intro;
    }
    return intro;
  }

  void _reload() {
    setState(() {
      _future = _fetch(attemptId: _loaded?.id);
    });
  }

  Future<void> _open(QuizIntroduction intro) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final retake = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => QuizPlayScreen(attemptId: intro.id)),
      );
      if (mounted && retake == false) {
        Navigator.of(context).pop();
        return;
      }
      if (mounted && SessionScope.of(context).member?.id == _memberId) {
        setState(() {
          _future = _fetch(attemptId: retake == true ? null : intro.id);
        });
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (SessionScope.of(context).member == null) return const LoginScreen();
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: const QaabilAppBar(showAppearance: true),
      body: FutureBuilder<QuizIntroduction>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(
                  MediaQuery.sizeOf(context).width < 400 ? 16 : 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      snapshot.error is ApiException
                          ? (snapshot.error as ApiException).message
                          : 'Could not load this quiz.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: _reload,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          final intro = snapshot.data!;
          return SingleChildScrollView(
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 400 ? 16 : 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                QuizEyebrow(switch (intro.level) {
                  'section' => 'Section exam',
                  'chapter' => 'Chapter test',
                  _ => 'Objective quiz',
                }),
                const SizedBox(height: 14),
                Semantics(
                  header: true,
                  child: Text(
                    intro.title,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 24),
                QuizPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.play_circle_outline,
                            color: palette.accent,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              intro.status == 'graded'
                                  ? 'Your completed quiz'
                                  : intro.status == 'pending'
                                  ? 'Your answers are saved'
                                  : 'Get ready',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Read the details below before you begin.',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: palette.textSecondary),
                      ),
                      const SizedBox(height: 24),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: QuizStat(
                                value: intro.questionCount.toString(),
                                label: 'Total Questions',
                                icon: Icons.quiz_outlined,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: QuizStat(
                                value: intro.totalMarks.toString(),
                                label: 'Total Marks',
                                icon: Icons.workspace_premium_outlined,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (intro.status == 'pending')
                        const Text(
                          'Grading pending. Your answers are saved. Continue to retry grading.',
                        )
                      else if (intro.status == 'graded')
                        Text(
                          'Score: ${intro.earnedMarks} / ${intro.totalMarks} marks',
                          style: Theme.of(context).textTheme.titleMedium,
                        )
                      else ...[
                        Text(
                          'Before you begin',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 16),
                        for (final instruction in intro.instructions)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.check_circle_outline,
                                  size: 19,
                                  color: palette.accent,
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Text(instruction)),
                              ],
                            ),
                          ),
                      ],
                      const SizedBox(height: 8),
                      Divider(color: palette.border),
                      const SizedBox(height: 16),
                      const Text(
                        'Your answers save as you go. Timed questions keep counting when you leave.',
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _opening ? null : () => _open(intro),
                        icon: const Icon(Icons.arrow_forward),
                        label: Text(_opening ? 'Opening…' : intro.actionLabel),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
