import 'objective_resources.dart';

class QuizPlay {
  QuizPlay.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      quizId = json['quiz_id'] as int,
      usesAiGrading = json['uses_ai_grading'] == true,
      title = json['title'] as String,
      status = json['status'] as String,
      serverTime = json['server_time'] as int,
      totalMarks = (json['total_marks'] as num).toDouble(),
      earnedMarks = (json['earned_marks'] as num?)?.toDouble(),
      percentage = (json['percentage'] as num?)?.toDouble(),
      questions = (json['questions'] as List)
          .map((q) => QuizQuestion.fromJson(Map<String, dynamic>.from(q)))
          .toList();
  final int id, quizId, serverTime;
  final String title, status;
  final bool usesAiGrading;
  final double totalMarks;
  final double? earnedMarks, percentage;
  final List<QuizQuestion> questions;
  bool get graded => status == 'graded';
  bool get pending => status == 'pending';
}

class QuizQuestion {
  QuizQuestion.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      title = json['title'] as String,
      type = json['type'] as String,
      marks = json['marks'] as int,
      explanationMarks = json['explanation_marks'] as int? ?? 0,
      durationSeconds = json['duration_seconds'] as int? ?? 0,
      expiresAt = json['expires_at'] as int?,
      hint = json['hint'] as String?,
      difficulty = json['difficulty'] as String?,
      options = {
        for (final o in json['options'] as List? ?? [])
          o['id'] as int: o['text'] as String,
      },
      blanks = {
        for (final b in json['blanks'] as List? ?? [])
          b['id'].toString(): b['label'] as String,
      },
      files = _files(json['files']),
      uploads = _files(json['uploads']),
      hasSuggested = json['has_suggested'] as bool? ?? false,
      answer = json['answer'],
      selfMark = json['self_mark'] as int?,
      review = json['review'] == null
          ? null
          : Map<String, dynamic>.from(json['review']);
  final int id, marks, explanationMarks, durationSeconds;
  final int? expiresAt, selfMark;
  final String title, type;
  final String? hint, difficulty;
  final Map<int, String> options;
  final Map<String, String> blanks;
  final List<LessonNote> files, uploads;
  final bool hasSuggested;
  final dynamic answer;
  final Map<String, dynamic>? review;
  bool get hasExplanation =>
      type == 'mcq_with_explanation' || type == 'blank_with_explanation';
  static List<LessonNote> _files(dynamic data) => (data as List? ?? [])
      .map((f) => LessonNote.fromJson(Map<String, dynamic>.from(f)))
      .toList();
}
