import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../auth/member_session.dart';
import '../models/objective_resources.dart';
import '../models/quiz_play.dart';
import '../services/member_api.dart';
import '../services/quiz_answer_picker.dart';
import '../theme/app_colors.dart';
import '../widgets/qaabil_app_bar.dart';
import '../widgets/quiz_presentation.dart';
import '../widgets/searchable_select.dart';
import 'login_screen.dart';

class QuizPlayScreen extends StatefulWidget {
  const QuizPlayScreen({super.key, required this.attemptId});
  final int attemptId;
  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen>
    with WidgetsBindingObserver {
  MemberSession? _session;
  int? _memberId;
  QuizPlay? _state;
  int _index = 0, _serverTime = 0;
  int _formVersion = 0, _generation = 0;
  final _invalidMarks = <int>{};
  final _clock = Stopwatch();
  final _scroll = ScrollController();
  final _answers = <int, dynamic>{};
  final _marks = <int, int?>{};
  final _revision = <int, int>{};
  final _dirty = <int>{};
  final _images = <int, Future<Uint8List>>{};
  Future<bool>? _saving;
  Timer? _ticker, _debounce;
  bool _busy = true;
  bool _aiSharingAccepted = false;
  String? _error;

  bool get _active =>
      mounted && _session?.member?.id == _memberId && _memberId != null;
  bool _valid(int generation) => _active && _generation == generation;
  int get _now => _serverTime + _clock.elapsedMilliseconds;
  QuizQuestion get _question => _state!.questions[_index];
  bool _expired(QuizQuestion q) => q.expiresAt != null && _now >= q.expiresAt!;
  bool _locked(QuizQuestion q) =>
      _busy || _expired(q) || (q.durationSeconds > 0 && q.expiresAt == null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted &&
          _state != null &&
          !_state!.graded &&
          !_state!.pending &&
          _state!.questions.isNotEmpty &&
          _question.durationSeconds > 0) {
        setState(() {});
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (_session != session || _memberId != session.member?.id) {
      _generation++;
      _saving = null;
      _debounce?.cancel();
      _invalidMarks.clear();
      _revision.clear();
      _session = session;
      _memberId = session.member?.id;
      _state = null;
      _aiSharingAccepted = false;
      _answers.clear();
      _marks.clear();
      _dirty.clear();
      _images.clear();
      _error = null;
      if (_memberId != null) unawaited(_load());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_saveAll());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _debounce?.cancel();
    _clock.stop();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  void _accept(QuizPlay value, {bool hydrate = false}) {
    final changedPhase = _state?.status != value.status;
    _state = value;
    if (changedPhase) {
      _scrollToTop();
      if (value.graded) unawaited(_session?.refreshStreak());
    }
    _serverTime = value.serverTime;
    _clock.reset();
    _clock.start();
    for (final q in value.questions) {
      if (hydrate || _expired(q)) {
        if (hydrate || jsonEncode(_answers[q.id]) != jsonEncode(q.answer)) {
          _formVersion++;
        }
        _invalidMarks.remove(q.id);
        _answers[q.id] = q.answer;
        _marks[q.id] = q.selfMark;
        _dirty.remove(q.id);
      }
    }
    if (value.graded || value.pending) _dirty.clear();
  }

  String _message(Object e) => e is ApiException
      ? e.message
      : 'Could not update this quiz. Please try again.';

  Future<void> _load() async {
    final session = _session!;
    final member = _memberId;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var value = await session.playQuiz(widget.attemptId);
      if (!_active || member != _memberId) return;
      if (!value.graded && !value.pending && value.questions.isNotEmpty) {
        _index = _index.clamp(0, value.questions.length - 1);
        if (value.questions[_index].durationSeconds > 0) {
          value = await session.startQuizQuestion(
            widget.attemptId,
            value.questions[_index].id,
          );
        }
      }
      if (_active && member == _memberId) {
        setState(() => _accept(value, hydrate: true));
      }
    } catch (e) {
      if (_active && member == _memberId) setState(() => _error = _message(e));
    } finally {
      if (_active && member == _memberId) setState(() => _busy = false);
    }
  }

  void _change(QuizQuestion q, dynamic value, {int? mark, bool score = false}) {
    if (_locked(q)) return;
    setState(() {
      if (score) {
        _marks[q.id] = mark;
      } else {
        _answers[q.id] = value;
      }
      _revision[q.id] = (_revision[q.id] ?? 0) + 1;
      _dirty.add(q.id);
      _error = null;
    });
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 250),
      () => unawaited(_saveAll()),
    );
  }

  Future<bool> _saveAll() {
    _invalidMarks.removeWhere(
      (id) => _state?.questions.any((q) => q.id == id && _expired(q)) ?? false,
    );
    if (_invalidMarks.isNotEmpty) {
      if (_active) {
        setState(() => _error = 'Enter a whole-number score from 0 to 100.');
      }
      return Future.value(false);
    }
    if (!_active || _state == null || _state!.graded || _state!.pending) {
      return Future.value(true);
    }
    final running = _saving;
    if (running != null) return running;
    final task = _writeAnswers();
    _saving = task;
    if (_active) setState(() {});
    return task.whenComplete(() {
      if (identical(_saving, task)) _saving = null;
      if (_active) setState(() {});
    });
  }

  Future<bool> _writeAnswers() async {
    final generation = _generation;
    try {
      while (_dirty.isNotEmpty && _valid(generation)) {
        final id = _dirty.first;
        final revision = _revision[id];
        final answer = jsonDecode(jsonEncode(_answers[id]));
        final value = await _session!.saveQuizAnswer(
          widget.attemptId,
          id,
          answer,
          _marks[id],
        );
        if (!_valid(generation)) return false;
        setState(() {
          _accept(value);
          if (_revision[id] == revision) _dirty.remove(id);
        });
      }
      return _valid(generation);
    } catch (e) {
      if (_valid(generation)) setState(() => _error = _message(e));
      return false;
    }
  }

  Future<void> _go(int target) async {
    final generation = _generation;
    if (_busy) return;
    _debounce?.cancel();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await _saveAll() || !_valid(generation)) return;
      final next = _state!.questions[target];
      if (next.durationSeconds > 0) {
        final value = await _session!.startQuizQuestion(
          widget.attemptId,
          next.id,
        );
        if (!_valid(generation)) return;
        setState(() => _accept(value));
      }
      if (_valid(generation)) {
        setState(() => _index = target);
        _scrollToTop();
      }
    } catch (e) {
      if (_valid(generation)) setState(() => _error = _message(e));
    } finally {
      if (_valid(generation)) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final generation = _generation;
    if (_busy) return;
    final hasWrittenExplanation =
        (_state!.pending && _state!.usesAiGrading) ||
        _state!.questions.any(
          (q) =>
              q.hasExplanation &&
              (_map(
                    _answers[q.id],
                  )['explanation']?.toString().trim().isNotEmpty ??
                  false),
        );
    final hasPlainWrittenAnswer = _state!.questions.any(
      (q) =>
          (q.type == 'short_answer' || q.type == 'paragraph') &&
          (_answers[q.id]?.toString().trim().isNotEmpty ?? false),
    );
    final sharingEligible = _session?.member?.canUseExternalServices == true;
    final sharesExplanation =
        (hasWrittenExplanation || hasPlainWrittenAnswer) && sharingEligible;
    if (!_state!.pending || (sharesExplanation && !_aiSharingAccepted)) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            sharesExplanation ? 'Submit with AI grading?' : 'Submit quiz?',
          ),
          content: SingleChildScrollView(
            child: Text(
              sharesExplanation
                  ? 'Your written explanations, question text and reference answers will be sent to Groq, our AI grading provider, to generate marks and feedback. Do not include private personal information in your answers. By choosing Agree and submit, you allow this sharing for this attempt. Choose Keep reviewing to cancel this request. Your answers will then be locked for grading.'
                  : (hasWrittenExplanation || hasPlainWrittenAnswer) &&
                        !sharingEligible
                  ? 'AI sharing is unavailable for your age range. Your answers will be saved, but written explanations will remain pending until an eligible grading method is available. You can choose Keep reviewing to go back.'
                  : 'Your saved answers will be locked and graded. You can review your result afterwards.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep reviewing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(sharesExplanation ? 'Agree and submit' : 'Submit'),
            ),
          ],
        ),
      );
      if (confirmed != true || !_valid(generation)) return;
      if (sharesExplanation) _aiSharingAccepted = true;
    }
    _debounce?.cancel();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await _saveAll() || !_valid(generation)) return;
      final result = await _session!.submitQuiz(
        widget.attemptId,
        aiConsent: sharesExplanation && _aiSharingAccepted,
      );
      if (_valid(generation)) setState(() => _accept(result, hydrate: true));
    } catch (e) {
      if (_valid(generation)) setState(() => _error = _message(e));
    } finally {
      if (_valid(generation)) setState(() => _busy = false);
    }
  }

  Future<void> _upload(QuizQuestion q) async {
    final generation = _generation;
    if (_locked(q)) return;
    QuizAnswerFile? selected;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      selected = await QuizAnswerPicker.pick();
      if (selected == null || !_valid(generation)) return;
      if (await selected.file.length() > 10 * 1024 * 1024) {
        throw const ApiException('Choose a file up to 10 MB.');
      }
      if (!await _saveAll() || !_valid(generation)) return;
      final value = await _session!.uploadQuizAnswer(
        widget.attemptId,
        q.id,
        selected.name,
        await selected.file.readAsBytes(),
      );
      if (_valid(generation)) setState(() => _accept(value, hydrate: true));
    } catch (e) {
      if (_valid(generation)) setState(() => _error = _message(e));
    } finally {
      await selected?.release();
      if (_valid(generation)) setState(() => _busy = false);
    }
  }

  Future<void> _document(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (_active) setState(() => _error = _message(e));
    }
  }

  Future<void> _suggested(QuizQuestion q) async {
    final generation = _generation;
    try {
      final files = await _session!.quizSuggested(widget.attemptId, q.id);
      if (!_valid(generation) || !mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Suggested answer'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: files
                  .map(
                    (f) => TextButton.icon(
                      onPressed: () => _document(
                        () => _session!.openQuizFile(widget.attemptId, f),
                      ),
                      icon: const Icon(Icons.description_outlined),
                      label: Text(f.name),
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (_valid(generation)) setState(() => _error = _message(e));
    }
  }

  Widget _files(List<LessonNote> files, {bool inlineImages = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: files.map((file) {
      if (inlineImages && file.mime.startsWith('image/')) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: FutureBuilder<Uint8List>(
            future: _images.putIfAbsent(
              file.id,
              () => _session!.quizFile(widget.attemptId, file.id),
            ),
            builder: (context, snapshot) => snapshot.hasData
                ? Image.memory(
                    snapshot.data!,
                    semanticLabel: file.name,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        Text('Could not display ${file.name}'),
                  )
                : TextButton(
                    onPressed: () => _document(
                      () => _session!.openQuizFile(widget.attemptId, file),
                    ),
                    child: Text('Open ${file.name}'),
                  ),
          ),
        );
      }
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () =>
              _document(() => _session!.openQuizFile(widget.attemptId, file)),
          icon: const Icon(Icons.description_outlined),
          label: Text(file.name),
        ),
      );
    }).toList(),
  );

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : {};

  Widget _text(
    QuizQuestion q,
    String key,
    String label,
    String value,
    ValueChanged<String> changed, {
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey('${q.id}-$key'),
      initialValue: value,
      enabled: !_locked(q),
      maxLines: lines,
      maxLength: 20000,
      decoration: InputDecoration(labelText: label, counterText: ''),
      onChanged: changed,
    ),
  );

  Widget _optionCard(bool selected, Widget child) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: selected ? palette.navyTint : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? palette.accent : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: child,
        ),
      ),
    );
  }

  Widget _choices(
    QuizQuestion q,
    dynamic selected,
    ValueChanged<dynamic> changed,
  ) {
    if (q.type == 'dropdown') {
      return SearchableSelect<int>(
        label: 'Choose your answer',
        value: selected is num ? selected.toInt() : null,
        options: q.options,
        onChanged: _locked(q) ? null : changed,
        child: InputDecorator(
          decoration: const InputDecoration(labelText: 'Choose your answer'),
          child: Text(q.options[selected] ?? 'Select an answer'),
        ),
      );
    }
    final multiple = q.type == 'multiple_choice';
    return RadioGroup<int>(
      groupValue: selected is num ? selected.toInt() : null,
      onChanged: (value) {
        if (!_locked(q)) changed(value);
      },
      child: Column(
        children: q.options.entries.map((o) {
          if (multiple) {
            final chosen = List<int>.from(selected is List ? selected : []);
            return _optionCard(
              chosen.contains(o.key),
              CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(o.value),
                value: chosen.contains(o.key),
                onChanged: _locked(q)
                    ? null
                    : (checked) {
                        checked == true
                            ? chosen.add(o.key)
                            : chosen.remove(o.key);
                        changed(chosen);
                      },
              ),
            );
          }
          return _optionCard(
            selected == o.key,
            RadioListTile<int>(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              title: Text(o.value),
              value: o.key,
              enabled: !_locked(q),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _answer(QuizQuestion q) {
    final answer = _answers[q.id];
    final hybrid = _map(answer);
    final blanks = q.type == 'blank_with_explanation'
        ? _map(hybrid['blanks'])
        : _map(answer);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if ({
          'single_choice',
          'multiple_choice',
          'dropdown',
          'mcq_with_explanation',
        }.contains(q.type))
          _choices(
            q,
            q.type == 'mcq_with_explanation' ? hybrid['selected'] : answer,
            (value) => _change(
              q,
              q.type == 'mcq_with_explanation'
                  ? {...hybrid, 'selected': value}
                  : value,
            ),
          ),
        if (q.type == 'multiple_choice')
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Select all correct answers. Incorrect choices reduce credit. Full marks require the exact correct set.',
            ),
          ),
        if (q.type == 'fill_in_the_blank' || q.type == 'blank_with_explanation')
          for (final blank in q.blanks.entries)
            _text(
              q,
              'blank-${blank.key}',
              blank.value,
              blanks[blank.key]?.toString() ?? '',
              (value) {
                final updated = {...blanks, blank.key: value};
                _change(
                  q,
                  q.type == 'blank_with_explanation'
                      ? {...hybrid, 'blanks': updated}
                      : updated,
                );
              },
            ),
        if (q.hasExplanation)
          _text(
            q,
            'explanation',
            'Explain your reasoning',
            hybrid['explanation']?.toString() ?? '',
            (value) => _change(q, {...hybrid, 'explanation': value}),
            lines: 4,
          ),
        if (q.type == 'short_answer' || q.type == 'paragraph')
          _text(
            q,
            'answer',
            'Your answer',
            answer?.toString() ?? '',
            (value) => _change(q, value),
            lines: q.type == 'paragraph' ? 6 : 2,
          ),
        if (q.type == 'file_upload') ...[
          _files(q.uploads),
          OutlinedButton.icon(
            onPressed: _locked(q) ? null : () => _upload(q),
            icon: const Icon(Icons.upload_file),
            label: const Text('Upload answer (up to 10 MB)'),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: ValueKey('${q.id}-self-mark'),
            initialValue: _marks[q.id]?.toString() ?? '',
            enabled: !_locked(q),
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Your score (0–100%)',
              helperText: 'After uploading, review the suggested answer and enter your score. No file means zero marks.',
            ),
            onChanged: (value) {
              final number = int.tryParse(value);
              if (value.isNotEmpty &&
                  (number == null || number < 0 || number > 100)) {
                _invalidMarks.add(q.id);
                setState(
                  () => _error = 'Enter a whole-number score from 0 to 100.',
                );
                return;
              }
              _invalidMarks.remove(q.id);
              _change(q, null, score: true, mark: number);
            },
          ),
        ],
        if (q.hasSuggested)
          TextButton.icon(
            onPressed: _busy ? null : () => _suggested(q),
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Reveal suggested answer'),
          ),
      ],
    );
  }

  String _marksText(num? value) =>
      (value ?? 0).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  String _reviewText(dynamic value) {
    if (value == null) return 'No answer';
    if (value is List) return value.map(_reviewText).join(', ');
    if (value is Map) return value.values.map(_reviewText).join(', ');
    if (value is String) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is Map || decoded is List) return _reviewText(decoded);
      } catch (_) {}
    }
    return value.toString();
  }

  Widget _reviewBlock(String label, String value, {bool highlight = false}) {
    final palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlight ? palette.tealTint : palette.elevated,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: highlight ? palette.teal : palette.textSecondary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(value),
        ],
      ),
    );
  }

  Widget _resultChoice(QuizQuestion q, MapEntry<int, String> option) {
    final palette = AppPalette.of(context);
    final correct = (q.review?['correct_option_ids'] as List? ?? []).contains(
      option.key,
    );
    final selected = (q.review?['selected_option_ids'] as List? ?? []).contains(
      option.key,
    );
    final color = correct
        ? palette.teal
        : selected
        ? palette.error
        : palette.textMuted;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: correct
            ? palette.tealTint
            : selected
            ? palette.coralTint
            : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: correct || selected
                ? color.withValues(alpha: .4)
                : palette.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 5,
          ),
          leading: Icon(
            correct
                ? Icons.check_circle_outline
                : selected
                ? Icons.cancel_outlined
                : Icons.circle_outlined,
            color: color,
            semanticLabel: correct
                ? 'Correct answer'
                : selected
                ? 'Incorrect selection'
                : 'Other option',
          ),
          title: Text(option.value),
          subtitle: selected
              ? const Text('Your answer')
              : correct
              ? const Text('Correct answer')
              : null,
        ),
      ),
    );
  }

  Widget _result() {
    final value = _state!;
    final palette = AppPalette.of(context);
    final earned = value.earnedMarks ?? 0;
    final missed = (value.totalMarks - earned).clamp(0, value.totalMarks);
    final stats = [
      QuizStat(
        value: _marksText(earned),
        label: 'Marks earned',
        icon: Icons.check_circle_outline,
        color: palette.teal,
      ),
      QuizStat(
        value: _marksText(missed),
        label: 'Marks missed',
        icon: Icons.cancel_outlined,
        color: palette.error,
      ),
      QuizStat(
        value: '${_marksText(value.percentage)}%',
        label: 'Accuracy',
        icon: Icons.analytics_outlined,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuizScoreHero(
          percentage: value.percentage ?? 0,
          earned: earned,
          total: value.totalMarks,
          onRetake: () => Navigator.pop(context, true),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.5
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final stat in stats)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: stat,
                      ),
                  ],
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < stats.length; i++) ...[
                        if (i > 0) const SizedBox(width: 12),
                        Expanded(child: stats[i]),
                      ],
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 28),
        const QuizEyebrow('Breakdown'),
        const SizedBox(height: 16),
        for (var index = 0; index < value.questions.length; index++) ...[
          Builder(
            builder: (context) {
              final q = value.questions[index];
              final marks =
                  q.marks + (q.hasExplanation ? q.explanationMarks : 0);
              final awarded = (q.review?['earned_marks'] as num?) ?? 0;
              final correct = awarded >= marks;
              final partial = !correct && awarded > 0;
              final color = correct
                  ? palette.teal
                  : partial
                  ? palette.amberText
                  : palette.error;
              return QuizPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        QuizBadge(
                          'Question ${index + 1}',
                          icon: Icons.quiz_outlined,
                        ),
                        QuizBadge(
                          correct
                              ? 'Correct'
                              : partial
                              ? 'Partially correct'
                              : 'Incorrect',
                          icon: correct
                              ? Icons.check_circle_outline
                              : partial
                              ? Icons.remove_circle_outline
                              : Icons.cancel_outlined,
                          color: color,
                          background: correct
                              ? palette.tealTint
                              : partial
                              ? palette.amberTint
                              : palette.coralTint,
                        ),
                        if (q.type == 'file_upload')
                          const QuizBadge(
                            'Self assessed',
                            icon: Icons.person_outline,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      q.title,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${_marksText(awarded)} / $marks marks',
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: color),
                    ),
                    const SizedBox(height: 12),
                    _files(q.files, inlineImages: true),
                    if (q.options.isNotEmpty)
                      for (final option in q.options.entries)
                        _resultChoice(q, option),
                    if (q.options.isEmpty && q.type != 'file_upload')
                      _reviewBlock(
                        'Your answer',
                        _reviewText(q.review?['answer_text']),
                      ),
                    if (q.hasExplanation)
                      _reviewBlock(
                        'Your explanation',
                        q.review?['explanation_text'] as String? ??
                            'No explanation',
                      ),
                    if ((q.review?['feedback'] as String? ?? '').isNotEmpty)
                      _reviewBlock(
                        'Feedback',
                        q.review!['feedback'] as String,
                        highlight: true,
                      ),
                    if ((q.review?['accepted_answers'] as List? ?? [])
                        .isNotEmpty)
                      _reviewBlock(
                        'Reference answer',
                        _reviewText(q.review!['accepted_answers']),
                      ),
                    for (final blank in q.review?['blanks'] as List? ?? [])
                      _reviewBlock(
                        'Reference · ${q.blanks[blank['id'].toString()] ?? 'Blank'}',
                        _reviewText(blank['answers']),
                      ),
                    if ((q.review?['explanation_reference'] as List? ?? [])
                        .isNotEmpty)
                      _reviewBlock(
                        'Explanation reference',
                        _reviewText(q.review!['explanation_reference']),
                      ),
                    _files(q.uploads),
                    if (q.hasSuggested)
                      TextButton.icon(
                        onPressed: () => _suggested(q),
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('Suggested answer'),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () =>
              _document(() => _session!.openQuizPdf(widget.attemptId)),
          icon: const Icon(Icons.download),
          label: const Text('Download result PDF'),
        ),
        const SizedBox(height: 12),
        Center(
          child: FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.refresh),
            label: const Text('Retake quiz'),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Back to Course'),
        ),
      ],
    );
  }

  Future<void> _reloadSaved() async {
    if (_dirty.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Reload saved answers?'),
          content: const Text(
            'Unsaved changes on this screen will be replaced by the server’s saved answers.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reload'),
            ),
          ],
        ),
      );
      if (confirmed != true || !_active) return;
    }
    await _saving;
    if (_active) await _load();
  }

  Widget _questionNavigation() {
    final palette = AppPalette.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < _state!.questions.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                selected: i == _index,
                label: 'Question ${i + 1}',
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: i == _index
                        ? palette.navyTint
                        : palette.surface,
                    foregroundColor: i == _index
                        ? palette.accent
                        : palette.textSecondary,
                    side: BorderSide(
                      color: i == _index ? palette.accent : palette.border,
                    ),
                  ),
                  onPressed: _busy ? null : () => _go(i),
                  child: Text('${i + 1}'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _questionPanel() {
    final palette = AppPalette.of(context);
    return QuizPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              QuizBadge(
                '${_question.marks + (_question.hasExplanation ? _question.explanationMarks : 0)} marks',
                icon: Icons.workspace_premium_outlined,
              ),
              if (_question.difficulty != null)
                QuizBadge(
                  _question.difficulty!,
                  icon: Icons.signal_cellular_alt,
                  color: palette.teal,
                  background: palette.tealTint,
                ),
            ],
          ),
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: Text(
              _question.title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800, height: 1.4),
            ),
          ),
          const SizedBox(height: 16),
          if (_question.durationSeconds > 0) ...[
            QuizTimerPanel(
              remaining: _question.expiresAt == null
                  ? null
                  : ((_question.expiresAt! - _now) / 1000).ceil(),
              duration: _question.durationSeconds,
            ),
            const SizedBox(height: 16),
          ],
          if ((_question.hint ?? '').isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Hint'),
                    content: Text(_question.hint!),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('View hint'),
              ),
            ),
          _files(_question.files, inlineImages: true),
          const SizedBox(height: 16),
          KeyedSubtree(
            key: ValueKey('${_question.id}-$_formVersion'),
            child: _answer(_question),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    final palette = AppPalette.of(context);
    final unsaved = _dirty.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    _saving != null
                        ? Icons.sync
                        : unsaved
                        ? Icons.edit_outlined
                        : Icons.check_circle_outline,
                    size: 16,
                    color: unsaved ? palette.amberText : palette.teal,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _saving != null
                          ? 'Saving…'
                          : unsaved
                          ? 'Changes not yet saved'
                          : 'Answers saved',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 12,
                runSpacing: 12,
                children: [
                  if (_index > 0)
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _go(_index - 1),
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Back'),
                    ),
                  if (_index < _state!.questions.length - 1)
                    FilledButton.icon(
                      onPressed: _busy ? null : () => _go(_index + 1),
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      label: const Text('Next'),
                    ),
                  FilledButton.icon(
                    onPressed: _busy ? null : _submit,
                    style: _index < _state!.questions.length - 1
                        ? FilledButton.styleFrom(
                            backgroundColor: palette.navyTint,
                            foregroundColor: palette.accent,
                          )
                        : null,
                    icon: const Icon(Icons.task_alt, size: 18),
                    label: Text(_busy ? 'Please wait…' : 'Submit quiz'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (SessionScope.of(context).member == null) return const LoginScreen();
    final state = _state;
    final palette = AppPalette.of(context);
    final playing =
        state != null &&
        !state.graded &&
        !state.pending &&
        state.questions.isNotEmpty;
    return PopScope(
      canPop: _dirty.isEmpty && _saving == null,
      onPopInvokedWithResult: (popped, result) async {
        if (!popped &&
            !_busy &&
            await _saveAll() &&
            _active &&
            context.mounted) {
          Navigator.pop(context, result);
        }
      },
      child: Scaffold(
        appBar: const QaabilAppBar(showAppearance: true),
        bottomNavigationBar: playing ? _footer() : null,
        body: state == null && _busy
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                controller: _scroll,
                padding: EdgeInsets.all(
                  MediaQuery.sizeOf(context).width < 400 ? 16 : 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state != null) ...[
                      Text(
                        state.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: palette.textSecondary,
                              height: 1.5,
                            ),
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: palette.coralTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: TextStyle(color: palette.error),
                          ),
                        ),
                      ),
                      if (_dirty.isNotEmpty)
                        TextButton(
                          onPressed: _busy ? null : () => _saveAll(),
                          child: const Text('Retry saving'),
                        ),
                      TextButton(
                        onPressed: _busy ? null : _reloadSaved,
                        child: const Text('Reload saved answers'),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (state?.graded == true)
                      _result()
                    else if (state?.pending == true)
                      QuizPanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: QuizBadge(
                                'Answers locked',
                                icon: Icons.lock_outline,
                                color: palette.amberText,
                                background: palette.amberTint,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Grading pending',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Your submitted answers are saved and locked. Retry grading to complete your result.',
                            ),
                            const SizedBox(height: 24),
                            FilledButton.icon(
                              onPressed: _busy ? null : _submit,
                              icon: const Icon(Icons.refresh),
                              label: Text(_busy ? 'Grading…' : 'Retry grading'),
                            ),
                          ],
                        ),
                      )
                    else if (playing) ...[
                      Text(
                        'Question ${_index + 1} of ${state.questions.length}',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (_index + 1) / state.questions.length,
                          minHeight: 5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      _questionNavigation(),
                      const SizedBox(height: 20),
                      _questionPanel(),
                    ],
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
