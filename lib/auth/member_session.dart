import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/member_api.dart';
import 'member.dart';
import '../models/member_course.dart';
import '../models/quiz_introduction.dart';
import '../models/quiz_play.dart';
import '../models/learning_streak.dart';
import '../models/objective_resources.dart';
import '../models/video_details.dart';
import '../models/past_papers.dart';
import '../models/video_submission.dart';
import '../services/note_files.dart';

abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  const SecureTokenStore(this.server);
  final String server;
  static const _storage = FlutterSecureStorage();
  String get _key => 'qaabil_member_token_${Uri.encodeComponent(server)}';
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// Small shared session: no state-management package and no stored password.
class MemberSession extends ChangeNotifier {
  MemberSession({required this.api, TokenStore? store, NoteFiles? noteFiles})
    : _store = store ?? SecureTokenStore(api.baseUrl),
      _noteFiles = noteFiles ?? NoteFiles();
  final MemberApi api;
  final TokenStore _store;
  final NoteFiles _noteFiles;
  Member? member;
  String? _token;
  bool busy = false;
  String? error;
  bool _closed = false;

  void _notify() {
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }

  Future<void> restore() async {
    if (!api.configured) return;
    busy = true;
    _notify();
    try {
      _token = await _store.read();
      final token = _token;
      if (token != null) {
        final restoredMember = await api.me(token);
        if (_token == token) member = restoredMember;
      }
    } on ApiException catch (e) {
      error = e.message;
      if (e.status == 401 || e.status == 403) {
        await _store.clear();
        _token = null;
      }
    } catch (_) {
      error = 'Could not restore your session. Please log in again.';
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<bool> login(String email, String password) async {
    if (busy) return false;
    busy = true;
    error = null;
    _notify();
    try {
      final result = await api.login(email, password);
      try {
        await _store.write(result.token);
      } catch (_) {
        await api.logout(result.token);
        rethrow;
      }
      _token = result.token;
      member = result.member;
      return true;
    } on ApiException catch (e) {
      error = e.message;
      return false;
    } catch (_) {
      error = 'Could not securely save your session. Please try again.';
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<T> _authorized<T>(Future<T> Function(String token) request) async {
    final token = _token;
    if (token == null || member == null) {
      throw const ApiException(
        'Please log in to view your learning.',
        status: 401,
      );
    }
    try {
      final result = await request(token);
      if (_token != token) {
        throw const ApiException(
          'Your account changed. Please reload this page.',
        );
      }
      return result;
    } on ApiException catch (e) {
      if (_token == token &&
          (e.status == 401 ||
              (e.status == 403 && e.code != 'age_restricted'))) {
        _token = null;
        member = null;
        error = e.message;
        _notify();
        try {
          await _noteFiles.clear();
          await _store.clear();
        } catch (_) {
          /* Keep private data hidden. */
        }
      }
      rethrow;
    }
  }

  Future<void> updateProfile(
    String fullName,
    String school, {
    String? username,
  }) => _changeProfile(
    (token) => api.updateProfile(token, fullName, school, username: username),
  );

  Future<void> updateAvatar(Uint8List bytes, String filename) =>
      _changeProfile((token) => api.updateAvatar(token, bytes, filename));

  Future<void> _changeProfile(Future<Member> Function(String) request) async {
    final token = _token;
    final updated = await _authorized(request);
    if (_token == token) {
      member = updated;
      _notify();
    }
  }

  Future<QuizPlay> playQuiz(int id) =>
      _authorized((token) => api.playQuiz(token, id));
  Future<QuizPlay> startQuizQuestion(int id, int question) =>
      _authorized((token) => api.startQuizQuestion(token, id, question));
  Future<QuizPlay> saveQuizAnswer(
    int id,
    int question,
    dynamic answer,
    int? selfMark,
  ) => _authorized(
    (token) => api.saveQuizAnswer(token, id, question, answer, selfMark),
  );
  Future<QuizPlay> submitQuiz(int id, {bool aiConsent = false}) =>
      _authorized((token) => api.submitQuiz(token, id, aiConsent: aiConsent));
  Future<QuizPlay> uploadQuizAnswer(
    int id,
    int question,
    String name,
    Uint8List bytes,
  ) => _authorized(
    (token) => api.uploadQuizAnswer(token, id, question, name, bytes),
  );
  Future<List<LessonNote>> quizSuggested(int id, int question) =>
      _authorized((token) => api.quizSuggested(token, id, question));
  Future<Uint8List> quizFile(int id, int file) =>
      _authorized((token) => api.quizFile(token, id, file));
  Future<void> openQuizFile(int id, LessonNote file) async {
    final token = _token;
    final bytes = await quizFile(id, file.id);
    await _noteFiles.open(
      file,
      bytes,
      () => token != null && token == _token && member != null,
    );
  }

  Future<void> openQuizPdf(int id) =>
      _openProgressReport(id, 'quiz-result-$id.pdf', api.quizPdf);

  Future<Uint8List> streakPdf() => _authorized(api.streakPdf);

  Future<void> openStreakPdf() async {
    final token = _token;
    final bytes = await streakPdf();
    await _noteFiles.open(
      LessonNote(
        id: 0,
        name: 'qaabil-streak.pdf',
        size: bytes.length,
        mime: 'application/pdf',
      ),
      bytes,
      () => _token != null && token == _token && member != null,
    );
  }

  LearningStreak? _cachedStreak;
  String? _streakToken;
  Future<void>? _refreshingStreak;
  String? _refreshStreakToken;
  LearningStreak? get currentStreak =>
      member != null && _streakToken == _token ? _cachedStreak : null;

  Future<LearningStreak> streak({Map<String, String>? preferences}) async {
    final token = _token;
    final value = await _authorized(
      (token) => api.streak(token, preferences: preferences),
    );
    if (!_closed && token != null && token == _token && member != null) {
      _cachedStreak = value;
      _streakToken = token;
      _notify();
    }
    return value;
  }

  Future<void> refreshStreak() {
    final running = _refreshingStreak;
    if (running != null && _refreshStreakToken == _token) return running;
    _refreshStreakToken = _token;
    final task = _refreshStreak();
    _refreshingStreak = task;
    task.whenComplete(() {
      if (identical(_refreshingStreak, task)) _refreshingStreak = null;
    });
    return task;
  }

  Future<void> _refreshStreak() async {
    if (member?.canLearn != true) return;
    try {
      await streak();
    } catch (_) {
      /* Header never blocks learning on network failure. */
    }
  }

  Future<void> registerStreakDevice(String deviceToken, String platform) =>
      _authorized(
        (token) => api.registerStreakDevice(token, deviceToken, platform),
      );

  Future<QuizIntroduction> startQuiz(int quizId) =>
      _authorized((token) => api.startQuiz(token, quizId));

  Future<QuizIntroduction> quizAttempt(int attemptId) =>
      _authorized((token) => api.quizAttempt(token, attemptId));

  Future<MemberCoursePage> courses({int page = 1, String search = ''}) =>
      _authorized((token) => api.courses(token, page: page, search: search));

  Future<
    ({
      Map<String, String> languages,
      Map<String, String> focuses,
      int? uploadMaxMb,
    })
  >
  submissionOptions() => _authorized(api.submissionOptions);

  Future<bool> submitVideo(Map<String, String> fields) =>
      _authorized((token) => api.submitVideo(token, fields));

  Future<bool> uploadVideo(
    Map<String, String> fields, {
    required String filename,
    required int size,
    required Stream<List<int>> stream,
    required void Function(double) onProgress,
  }) => _authorized(
    (token) => api.uploadVideo(
      token,
      fields,
      filename: filename,
      size: size,
      stream: stream,
      onProgress: onProgress,
    ),
  );

  Future<VideoSubmission> submission(int id) =>
      _authorized((token) => api.submission(token, id));

  Future<void> deleteSubmission(int id) =>
      _authorized((token) => api.deleteSubmission(token, id));

  Future<void> updateSubmission(int id, Map<String, String> fields) =>
      _authorized((token) => api.updateSubmission(token, id, fields));

  Future<SubmissionPage> submissions({int page = 1}) =>
      _authorized((token) => api.submissions(token, page: page));

  Future<PastPaperPage> pastPapers({
    String search = '',
    int? course,
    int? year,
    String? sitting,
    int page = 1,
  }) => _authorized(
    (token) => api.pastPapers(
      token: token,
      search: search,
      course: course,
      year: year,
      sitting: sitting,
      page: page,
    ),
  );

  Future<int> savePaperScore(int paperId, int score) =>
      _authorized((token) => api.savePaperScore(token, paperId, score));

  Future<void> openPaperReport(int courseId) =>
      _openProgressReport(courseId, 'past-papers-report.pdf', api.paperReport);

  Future<void> openCourseReport(int courseId) => _openProgressReport(
    courseId,
    'course-progress-report.pdf',
    api.courseReport,
  );

  Future<void> _openProgressReport(
    int courseId,
    String name,
    Future<Uint8List> Function(String, int) download,
  ) async {
    final token = _token;
    final bytes = await _authorized((token) => download(token, courseId));
    await _noteFiles.open(
      LessonNote(
        id: courseId,
        name: name,
        size: bytes.length,
        mime: 'application/pdf',
      ),
      bytes,
      () => _token != null && _token == token && member != null,
    );
  }

  Future<void> openPaperDocument(int paperId, PaperDocument file) async {
    final token = _token;
    final bytes = await _authorized(
      (token) => api.paperDocument(token, paperId, file),
    );
    await _noteFiles.open(
      file,
      bytes,
      () => _token != null && _token == token && member != null,
    );
  }

  Future<MemberCourse> course(int id) =>
      _authorized((token) => api.course(token, id));

  Future<ObjectiveResources> resources(int objectiveId) =>
      _authorized((token) => api.resources(token, objectiveId));

  Future<VideoPlayback> video(int videoId) =>
      _authorized((token) => api.video(token, videoId));

  Future<VideoDetails> videoDetails(int id) =>
      _authorized((token) => api.videoDetails(token, id));
  int contentVisibilityVersion = 0;

  Future<void> blockVideoAuthor(int id, {int? reviewId}) async {
    await _authorized(
      (token) => api.blockVideoAuthor(token, id, reviewId: reviewId),
    );
    contentVisibilityVersion++;
    _notify();
  }

  Future<List<({int id, String name})>> blockedAuthors() =>
      _authorized(api.blockedAuthors);

  Future<void> unblockAuthor(int id) async {
    await _authorized((token) => api.unblockAuthor(token, id));
    contentVisibilityVersion++;
    _notify();
  }

  Future<void> reportVideoContent(
    int id, {
    required int? reviewId,
    required bool reportAuthor,
    required String reason,
  }) => _authorized(
    (token) => api.reportVideoContent(
      token,
      id,
      reviewId: reviewId,
      reportAuthor: reportAuthor,
      reason: reason,
    ),
  );

  Future<VideoReviewPage> videoReviews(int id, {int page = 1}) =>
      _authorized((token) => api.videoReviews(token, id, page: page));
  Future<void> submitVideoReview(int id, int rating, String text) =>
      _authorized((token) => api.submitVideoReview(token, id, rating, text));
  Future<void> deleteVideoReview(int id, int review) =>
      _authorized((token) => api.deleteVideoReview(token, id, review));

  Future<void> openVideoMaterial(int id, VideoMaterial file) async {
    final token = _token;
    final bytes = await _authorized(
      (token) => api.videoMaterial(token, id, file),
    );
    await _noteFiles.open(
      file,
      bytes,
      () => _token != null && _token == token && member != null,
    );
  }

  Future<void> openCurriculumNote(
    String kind,
    int resourceId,
    LessonNote note,
  ) async {
    final token = _token;
    final bytes = await _authorized(
      (token) => api.curriculumNote(token, kind, resourceId, note.id),
    );
    await _noteFiles.open(
      note,
      bytes,
      () => _token != null && _token == token && member != null,
    );
  }

  Future<void> openNote(int objectiveId, LessonNote note) async {
    final token = _token;
    final bytes = await _authorized(
      (token) => api.note(token, objectiveId, note.id),
    );
    await _noteFiles.open(
      note,
      bytes,
      () => _token != null && _token == token && member != null,
    );
  }

  Future<void> declareDateOfBirth(String dateOfBirth) async {
    final token = _token;
    if (token == null) throw const ApiException('Please sign in again.');
    await api.declareDateOfBirth(token, dateOfBirth);
    final updated = await api.me(token);
    if (_token == token) {
      member = updated;
      _notify();
    }
  }

  Future<String> requestAccountDeletion(String password) async {
    final token = _token;
    if (token == null) throw const ApiException('Please sign in again.');
    final receipt = await api.requestAccountDeletion(token, password);
    // The server already revoked every token. Clear identity even if OS cache cleanup fails.
    if (_token == token) {
      _token = null;
      member = null;
      error = null;
      try {
        await _store.clear();
      } catch (_) {
        /* Revoked server-side. */
      }
      try {
        await _noteFiles.clear();
      } catch (_) {
        /* Temporary OS cache. */
      }
      _notify();
    }
    return receipt;
  }

  Future<bool> logout() async {
    if (busy) return false;
    busy = true;
    error = null;
    _notify();
    try {
      if (_token != null) {
        try {
          await api.logout(_token!);
        } on ApiException catch (e) {
          if (e.status != 401) rethrow;
        }
      }
      await _noteFiles.clear();
      await _store.clear();
      _token = null;
      member = null;
      return true;
    } on ApiException catch (e) {
      error = e.message;
      return false;
    } catch (_) {
      error = 'Could not sign out. Please try again.';
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }
}

class SessionScope extends InheritedNotifier<MemberSession> {
  const SessionScope({
    super.key,
    required MemberSession session,
    required super.child,
  }) : super(notifier: session);
  static MemberSession of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SessionScope>()!.notifier!;
}
