Map<String, dynamic> streakFixture({int current=2, int quizzes=0, bool locked=false}) => {
  'current':current,'longest':4,'freezes':1,'today':'2026-11-28','timezone':'Asia/Karachi',
  'quizzes_today':quizzes,'daily_target':1,'completed_today':quizzes>=1,'timezone_locked':locked,
  'rules':{'freezes_enabled':true,'extra_per_freeze':2,'max_freezes':3,'allow_repeats':false,'require_pass':false},
  'preferences':{'email_enabled':false,'push_enabled':false,'reminder_time':'19:00'},
  'history':<Map<String,dynamic>>[],
};
