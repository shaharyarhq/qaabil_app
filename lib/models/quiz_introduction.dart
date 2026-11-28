class QuizIntroduction {
  const QuizIntroduction({
    required this.id,
    required this.quizId,
    required this.title,
    required this.courseName,
    required this.level,
    required this.questionCount,
    required this.totalMarks,
    required this.status,
    required this.resumed,
    required this.webPath,
    required this.instructions,
    this.earnedMarks,
    this.percentage,
  });

  final int id, quizId, questionCount, totalMarks;
  final String title, courseName, level, status, webPath;
  final bool resumed;
  final List<String> instructions;
  final num? earnedMarks;
  final double? percentage;

  factory QuizIntroduction.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as int;
    final quizId = json['quiz_id'] as int;
    final status = json['status'] as String;
    final webPath = json['web_path'] as String;
    final expectedPath = status == 'graded'
        ? '/member/quiz/$id/result'
        : '/member/quiz/$quizId/take';
    if (!{'in_progress', 'pending', 'graded'}.contains(status) ||
        webPath != expectedPath) {
      throw const FormatException('Invalid quiz introduction');
    }
    return QuizIntroduction(
      id: id,
      quizId: quizId,
      title: json['title'] as String,
      courseName: json['course_name'] as String,
      level: json['level'] as String,
      questionCount: json['question_count'] as int,
      totalMarks: json['total_marks'] as int,
      status: status,
      resumed: json['resumed'] as bool,
      webPath: webPath,
      instructions: (json['instructions'] as List).cast<String>(),
      earnedMarks: json['earned_marks'] as num?,
      percentage: (json['percentage'] as num?)?.toDouble(),
    );
  }

  String get actionLabel => switch (status) {
    'pending' => 'Continue grading',
    'graded' => 'View result',
    _ => resumed ? 'Resume quiz' : 'Start quiz',
  };
}
