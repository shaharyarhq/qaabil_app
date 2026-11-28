Map<String, dynamic> quizPlayFixture({
  int id = 345,
  int quizId = 12,
  String status = 'in_progress',
  List<Map<String, dynamic>>? questions,
}) => {
  'id': id,
  'quiz_id': quizId,
  'title': 'Native demo quiz',
  'status': status,
  'server_time': DateTime(2026).millisecondsSinceEpoch,
  'total_marks': 3,
  'earned_marks': status == 'graded' ? 2 : null,
  'percentage': status == 'graded' ? 66.67 : null,
  'questions': status == 'pending' ? [] : questions ?? [quizQuestionFixture()],
};

Map<String, dynamic> quizQuestionFixture({
  int id = 1,
  String type = 'multiple_choice',
  int? expiresAt,
  int duration = 0,
  dynamic answer,
}) => {
  'id': id,
  'title': 'Select the even numbers.',
  'type': type,
  'marks': 3,
  'explanation_marks': 0,
  'difficulty': 'Rookie',
  'hint': 'Numbers divisible by two.',
  'duration_seconds': duration,
  'expires_at': expiresAt,
  'answer': answer,
  'self_mark': null,
  'options': [
    {'id': 2, 'text': '2'},
    {'id': 4, 'text': '4'},
    {'id': 3, 'text': '3'},
  ],
  'blanks': [
    {'id': 10, 'label': 'Missing word'},
  ],
  'files': [],
  'uploads': [],
  'has_suggested': false,
  'review': null,
};
