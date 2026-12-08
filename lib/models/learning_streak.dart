class LearningStreak {
  LearningStreak.fromJson(Map<String, dynamic> json)
    : current = (json['current'] as num).toInt(),
      longest = (json['longest'] as num).toInt(),
      freezes = (json['freezes'] as num).toInt(),
      quizzesToday = (json['quizzes_today'] as num).toInt(),
      dailyTarget = (json['daily_target'] as num).toInt(),
      timezone = json['timezone'] as String,
      timezoneOptions = List<String>.from(
        json['timezone_options'] as List? ?? [json['timezone'] as String],
      ),
      timezoneLocked = json['timezone_locked'] == true,
      completedToday = json['completed_today'] == true,
      rules = Map<String, dynamic>.from(json['rules'] as Map),
      preferences = Map<String, dynamic>.from(json['preferences'] as Map),
      history = List<Map<String, dynamic>>.from(
        (json['history'] as List).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
  final int current, longest, freezes, quizzesToday, dailyTarget;
  final String timezone;
  final List<String> timezoneOptions;
  final bool timezoneLocked, completedToday;
  final Map<String, dynamic> rules, preferences;
  final List<Map<String, dynamic>> history;
}
