import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../auth/member.dart';
import 'device_timezone.dart';
import '../models/member_course.dart';
import '../models/quiz_introduction.dart';
import '../models/quiz_play.dart';
import '../models/learning_streak.dart';
import '../models/catalogue_course.dart';
import '../models/objective_resources.dart';
import '../models/video_details.dart';
import '../models/past_papers.dart';
import '../models/video_submission.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.status, this.code});
  final String message;
  final int? status;
  final String? code;
}

/// Configure the server at build time; credentials never go in the app code.
class MemberApi {
  String? _privacyError(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      return body is Map && body['code'] == 'age_restricted'
          ? 'age_restricted'
          : null;
    } catch (_) {
      return null;
    }
  }

  MemberApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = baseUrl ?? const String.fromEnvironment('API_BASE_URL');

  final http.Client _client;
  final String baseUrl;
  bool get configured => baseUrl.isNotEmpty;

  Uri _baseUri() {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw const ApiException('The Qaabil service is not configured yet.');
    }
    // HTTP is permitted only for explicit debug builds against a local server.
    const release = bool.fromEnvironment('dart.vm.product');
    if (uri.scheme != 'https' && (release || uri.scheme != 'http')) {
      throw const ApiException(
        'A secure member service connection is required.',
      );
    }
    return uri;
  }

  Uri _uri(String path, {bool public = false}) {
    final base = _baseUri();
    return Uri.parse(
      '${base.toString().replaceFirst(RegExp(r'/+$'), '')}/${public ? '' : 'member/'}$path',
    );
  }

  Future<Map<String, dynamic>> _request(
    String path, {
    String? token,
    Map<String, String>? body,
    bool post = false,
    bool delete = false,
    bool public = false,
  }) async {
    final uri = _uri(path, public: public);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (token != null && DeviceTimezone.current != null)
        'X-Timezone': DeviceTimezone.current!,
      if (token != null) 'Authorization': 'Bearer $token',
    };
    try {
      final response =
          await (delete
                  ? _client.delete(uri, headers: headers)
                  : post
                  ? _client.post(uri, headers: headers, body: body)
                  : _client.get(uri, headers: headers))
              .timeout(const Duration(seconds: 20));
      Map<String, dynamic> data;
      try {
        data = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        throw const ApiException(
          'The member service returned an unexpected response.',
        );
      }
      if (response.statusCode >= 200 && response.statusCode < 300) return data;
      // Never show framework exception details from a development server.
      final message = switch (response.statusCode) {
        401 => 'Your session has expired. Please log in again.',
        403 =>
          path == 'login'
              ? 'This account cannot use member sign-in. Two-factor accounts are not supported yet.'
              : 'Your account cannot access this member feature.',
        404 => 'This resource is no longer available.',
        422 =>
          path.startsWith('streak')
              ? 'Check the reminder time and timezone. Your timezone cannot change after your first quiz.'
              : path == 'me' &&
                    (data['errors'] as Map?)?.containsKey('name') == true
              ? 'Choose an available username of up to 60 characters.'
              : path.endsWith('/block-author')
              ? 'This author cannot be blocked.'
              : path.endsWith('/report')
              ? 'Enter a short reason for the report.'
              : path == 'password/request'
              ? 'Enter a valid email address.'
              : path == 'password/reset'
              ? ((data['errors'] as Map?)?.containsKey('token') == true
                    ? 'This reset code is invalid or expired. Request a new one and try again.'
                    : 'Check your email and password. Use at least 8 characters and confirm your password.')
              : path == 'submissions' || path.startsWith('submissions/')
              ? _submissionValidationMessage(data)
              : path == 'me'
              ? 'Use 120 characters or fewer for each profile field.'
              : path.endsWith('/score')
              ? 'Check the marks allowed for this paper and try again.'
              : path.startsWith('past-papers')
              ? 'Please shorten the paper search or choose another filter.'
              : public
              ? 'Please use a shorter search or choose another course filter.'
              : path.contains('/reviews')
              ? ((data['errors'] as Map?)?['review'] is List &&
                        ((data['errors'] as Map)['review'] as List).contains(
                          'You have already reviewed this video.',
                        )
                    ? 'You have already reviewed this video.'
                    : 'Choose 1–5 stars and keep your review within 1,000 characters.')
              : 'The email or password is incorrect.',
        429 => 'Too many attempts. Please wait a minute and try again.',
        _ => 'The member service is unavailable. Please try again later.',
      };
      throw ApiException(
        _privacyError(response) == 'age_restricted'
            ? 'This feature is unavailable for your age range.'
            : message,
        status: response.statusCode,
        code: _privacyError(response),
      );
    } on TimeoutException {
      throw const ApiException('The connection timed out. Please try again.');
    } on http.ClientException {
      throw const ApiException(
        'Cannot connect. Check your internet connection and try again.',
      );
    }
  }

  Future<CataloguePage> catalogue({
    String search = '',
    int? qualification,
    String sort = 'newest',
    int page = 1,
  }) async {
    final query = Uri(
      queryParameters: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (qualification != null) 'qualification': '$qualification',
        'sort': sort,
        'page': '$page',
      },
    ).query;
    final data = await _request('courses?$query', public: true);
    try {
      return CataloguePage.fromJson(data);
    } catch (_) {
      throw const ApiException(
        'Could not read the course catalogue. Please try again.',
      );
    }
  }

  Future<MemberCourse> publicCourse(int id) async {
    final data = await _request('courses/$id', public: true);
    try {
      return MemberCourse.fromJson(data['data'] as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException('Could not read this course. Please try again.');
    }
  }

  Future<({String token, Member member})> login(
    String email,
    String password,
  ) async {
    final data = await _request(
      'login',
      post: true,
      body: {
        'email': email,
        'password': password,
        'device_name': 'Qaabil mobile',
      },
    );
    try {
      return (
        token: data['token'] as String,
        member: Member.fromJson(
          data['user'] as Map<String, dynamic>,
          origin: _baseUri(),
        ),
      );
    } catch (_) {
      throw const ApiException(
        'The member service returned an unexpected response.',
      );
    }
  }

  Future<void> requestPasswordReset(String email) async {
    await _request('password/request', post: true, body: {'email': email});
  }

  Future<void> resetPassword(
    String email,
    String code,
    String password,
    String confirmation,
  ) async {
    await _request(
      'password/reset',
      post: true,
      body: {
        'email': email,
        'token': code,
        'password': password,
        'password_confirmation': confirmation,
      },
    );
  }

  Future<void> declareDateOfBirth(String token, String dateOfBirth) async {
    await _request(
      'privacy/age',
      token: token,
      post: true,
      body: {'date_of_birth': dateOfBirth},
    );
  }

  Future<String> requestAccountDeletion(String token, String password) async {
    final data = await _request(
      'privacy/delete-account',
      token: token,
      post: true,
      body: {'password': password, 'confirmation': 'DELETE'},
    );
    return data['receipt'] as String;
  }

  Future<Member> me(String token) async {
    return _parseProfile(await _request('me', token: token));
  }

  Future<Member> updateProfile(
    String token,
    String fullName,
    String school, {
    String? username,
  }) async {
    return _parseProfile(
      await _request(
        'me',
        token: token,
        post: true,
        body: {
          'full_name': fullName.trim(),
          'school': school.trim(),
          'name': ?username,
        },
      ),
    );
  }

  Future<Member> updateAvatar(
    String token,
    Uint8List bytes,
    String filename,
  ) async {
    final request = http.MultipartRequest('POST', _uri('me/avatar'))
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      })
      ..files.add(
        http.MultipartFile.fromBytes('photo', bytes, filename: filename),
      );
    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 45));
      if (response.statusCode == 200) {
        return _parseProfile(jsonDecode(response.body) as Map<String, dynamic>);
      }
      final message = switch (response.statusCode) {
        401 => 'Your session has expired. Please log in again.',
        413 || 422 => 'Choose a JPEG, PNG, or WebP photo up to 5 MB.',
        429 => 'Too many attempts. Please wait a minute and try again.',
        _ => 'Could not update your profile photo. Please try again.',
      };
      throw ApiException(
        _privacyError(response) == 'age_restricted'
            ? 'This feature is unavailable for your age range.'
            : message,
        status: response.statusCode,
        code: _privacyError(response),
      );
    } on TimeoutException {
      throw const ApiException('The upload timed out. Please try again.');
    } on http.ClientException {
      throw const ApiException(
        'The upload connection failed. Please try again.',
      );
    } on FormatException {
      throw const ApiException(
        'The member service returned an unexpected response.',
      );
    }
  }

  Member _parseProfile(Map<String, dynamic> data) {
    try {
      return Member.fromJson(
        data['user'] as Map<String, dynamic>,
        origin: _baseUri(),
      );
    } catch (_) {
      throw const ApiException(
        'The member service returned an unexpected response.',
      );
    }
  }

  Future<
    ({
      Map<String, String> languages,
      Map<String, String> focuses,
      int? uploadMaxMb,
    })
  >
  submissionOptions(String token) async {
    final data = await _request('submissions/options', token: token);
    try {
      return (
        languages: Map<String, String>.from(data['languages'] as Map),
        focuses: Map<String, String>.from(data['focuses'] as Map),
        uploadMaxMb: data['upload_max_mb'] as int?,
      );
    } catch (_) {
      throw const ApiException('Could not read the video submission options.');
    }
  }

  Future<bool> submitVideo(String token, Map<String, String> fields) async {
    final data = await _request(
      'submissions',
      token: token,
      post: true,
      body: fields,
    );
    return data['created'] == true;
  }

  Future<bool> uploadVideo(
    String token,
    Map<String, String> fields, {
    required String filename,
    required int size,
    required Stream<List<int>> stream,
    required void Function(double) onProgress,
  }) async {
    var sent = 0;
    final tracked = stream.map((chunk) {
      sent += chunk.length;
      onProgress((sent / size).clamp(0.0, 1.0));
      return chunk;
    });
    final request = http.MultipartRequest('POST', _uri('submissions/upload'))
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      })
      ..fields.addAll(fields)
      ..files.add(
        http.MultipartFile('file', tracked, size, filename: filename),
      );
    final client = http.Client();
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(minutes: 4));
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.statusCode == 201;
      }
      final message = switch (response.statusCode) {
        401 => 'Your session has expired. Please log in again.',
        403 => 'Your account cannot submit videos.',
        404 => 'This learning objective is no longer available.',
        409 => 'This file is already being submitted. Try again shortly.',
        413 => 'This file is too large for the server.',
        422 => 'Check the form and choose a supported video file.',
        429 => 'Too many submissions. Please wait a minute and try again.',
        503 => 'Video file uploads are currently unavailable.',
        _ => 'The video could not be uploaded. Please try again.',
      };
      throw ApiException(
        _privacyError(response) == 'age_restricted'
            ? 'This feature is unavailable for your age range.'
            : message,
        status: response.statusCode,
        code: _privacyError(response),
      );
    } on TimeoutException {
      throw const ApiException('The upload timed out. Please try again.');
    } on http.ClientException {
      throw const ApiException(
        'The upload connection failed. Please try again.',
      );
    } finally {
      client.close();
    }
  }

  String _submissionValidationMessage(Map<String, dynamic> data) {
    final urlErrors = (data['errors'] as Map?)?['video_url'];
    const duplicate = 'You already submitted this video for this objective.';
    if (urlErrors is List && urlErrors.contains(duplicate)) return duplicate;
    if (urlErrors is List) return 'Enter a valid HTTPS YouTube link.';
    return 'Check the required fields and try again.';
  }

  Future<VideoSubmission> submission(String token, int id) async {
    final data = await _request('submissions/$id', token: token);
    try {
      return VideoSubmission.fromJson(data);
    } catch (_) {
      throw const ApiException('Could not read this video submission.');
    }
  }

  Future<void> updateSubmission(
    String token,
    int id,
    Map<String, String> fields,
  ) async {
    await _request('submissions/$id', token: token, post: true, body: fields);
  }

  Future<void> deleteSubmission(String token, int id) async {
    await _request('submissions/$id', token: token, delete: true);
  }

  Future<SubmissionPage> submissions(String token, {int page = 1}) async {
    final data = await _request('submissions?page=$page', token: token);
    try {
      return SubmissionPage.fromJson(data);
    } catch (_) {
      throw const ApiException(
        'Could not read your video submissions. Please try again.',
      );
    }
  }

  Future<PastPaperPage> pastPapers({
    required String token,
    String search = '',
    int? course,
    int? year,
    String? sitting,
    int page = 1,
  }) async {
    final query = Uri(
      queryParameters: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (course != null) 'course': '$course',
        if (year != null) 'year': '$year',
        if (sitting != null && sitting.isNotEmpty) 'sitting': sitting,
        'page': '$page',
      },
    ).query;
    final data = await _request('past-papers?$query', token: token);
    try {
      return PastPaperPage.fromJson(data);
    } catch (_) {
      throw const ApiException('Could not read past papers. Please try again.');
    }
  }

  Future<int> savePaperScore(String token, int paperId, int score) async {
    final response = await _request(
      'past-papers/$paperId/score',
      token: token,
      post: true,
      body: {'score': '$score'},
    );
    final saved = response['score'];
    if (saved is! int) {
      throw const ApiException(
        'Could not confirm your saved marks. Please try again.',
      );
    }
    return saved;
  }

  Future<Uint8List> paperReport(String token, int courseId) =>
      _progressReport(token, 'past-papers/reports/$courseId');

  Future<Uint8List> courseReport(String token, int courseId) =>
      _progressReport(token, 'courses/$courseId/report');

  Future<Uint8List> _progressReport(String token, String path) async {
    final bytes = await _download(
      token,
      path,
      failureMessage:
          'Could not download the progress report. Please try again.',
    );
    if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw const ApiException(
        'The progress report did not arrive as a PDF. Please try again.',
      );
    }
    return bytes;
  }

  Future<Uint8List> paperDocument(
    String token,
    int paperId,
    PaperDocument file,
  ) {
    if (!{
      'question_paper',
      'marking_scheme',
      'examiners_report',
    }.contains(file.kind)) {
      throw const ApiException('This paper document is unavailable.');
    }
    return _download(token, 'past-papers/$paperId/files/${file.kind}');
  }

  Future<MemberCoursePage> courses(
    String token, {
    int page = 1,
    String search = '',
  }) async {
    final query = Uri(
      queryParameters: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'page': '$page',
      },
    ).query;
    final data = await _request('courses?$query', token: token);
    try {
      final page = MemberCoursePage.fromJson(data);
      if (page.courses.any((course) => course.progress == null)) {
        throw const FormatException('Missing member progress');
      }
      return page;
    } catch (_) {
      throw const ApiException(
        'The learning service returned an unexpected response.',
      );
    }
  }

  Future<MemberCourse> course(String token, int id) async {
    final data = await _request('courses/$id', token: token);
    try {
      return MemberCourse.fromJson(data['data'] as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException(
        'The learning service returned an unexpected response.',
      );
    }
  }

  Future<ObjectiveResources> resources(String token, int objectiveId) async {
    final data = await _request(
      'objectives/$objectiveId/resources',
      token: token,
    );
    try {
      return ObjectiveResources.fromJson(data['data'] as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException(
        'The learning service returned an unexpected response.',
      );
    }
  }

  Uri courseWebsiteUrl(int id) => _baseUri().replace(path: '/courses/$id');

  Future<Map<String, dynamic>> _quizRequest(
    String token,
    String path, {
    Map<String, dynamic>? body,
    bool post = false,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      final headers = {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };
      final response =
          await (post
                  ? _client.post(
                      _uri(path),
                      headers: headers,
                      body: jsonEncode(body ?? {}),
                    )
                  : _client.get(_uri(path), headers: headers))
              .timeout(timeout);
      return _quizResponse(response);
    } on TimeoutException {
      throw const ApiException(
        'The quiz request timed out. Reopen the attempt to check whether it was saved.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Cannot reach the quiz service. Check your connection and retry.',
      );
    }
  }

  Map<String, dynamic> _quizResponse(http.Response response) {
    final status = response.statusCode;
    if (status == 401 || status == 403) {
      throw ApiException(
        'Your session has expired. Please log in again.',
        status: status,
      );
    }
    if (status == 429) {
      throw const ApiException(
        'Too many quiz requests. Wait a minute, then retry.',
        status: 429,
      );
    }
    if (status == 409) {
      throw const ApiException(
        'This quiz has changed or was submitted. Reload to see its current state.',
        status: 409,
      );
    }
    if (status == 422) {
      throw const ApiException(
        'Check your answers and file format. Uploaded answers require a score from 0 to 100; skipped file questions receive zero marks.',
        status: 422,
      );
    }
    if (status < 200 || status >= 300) {
      throw ApiException(
        status == 404 ? 'This quiz is no longer available.' : 'The quiz service is unavailable. Your saved attempt can be reopened.',
        status: status,
      );
    }
    try {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw const ApiException(
        'The quiz service returned an unexpected response.',
      );
    }
  }

  QuizPlay _quizPlay(Map<String, dynamic> data, int id) {
    try {
      final result = QuizPlay.fromJson(data['data'] as Map<String, dynamic>);
      if (result.id != id ||
          !{'in_progress', 'pending', 'graded'}.contains(result.status)) {
        throw const FormatException();
      }
      return result;
    } catch (_) {
      throw const ApiException(
        'The quiz service returned an unexpected attempt.',
      );
    }
  }

  Future<LearningStreak> streak(
    String token, {
    Map<String, String>? preferences,
  }) async {
    final value = await _request(
      preferences == null ? 'streak' : 'streak/preferences',
      token: token,
      post: preferences != null,
      body: preferences,
    );
    try {
      return LearningStreak.fromJson(value['data'] as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException(
        'The streak service returned an unexpected response.',
      );
    }
  }

  Future<void> registerStreakDevice(
    String token,
    String deviceToken,
    String platform,
  ) async {
    await _request(
      'streak/device',
      token: token,
      post: true,
      body: {'token': deviceToken, 'platform': platform},
    );
  }

  Future<QuizPlay> playQuiz(String token, int id) async =>
      _quizPlay(await _quizRequest(token, 'quiz-attempts/$id/play'), id);

  Future<QuizPlay> startQuizQuestion(
    String token,
    int id,
    int question,
  ) async => _quizPlay(
    await _quizRequest(
      token,
      'quiz-attempts/$id/questions/$question/start',
      post: true,
    ),
    id,
  );

  Future<QuizPlay> saveQuizAnswer(
    String token,
    int id,
    int question,
    dynamic answer,
    int? selfMark,
  ) async => _quizPlay(
    await _quizRequest(
      token,
      'quiz-attempts/$id/questions/$question/answer',
      post: true,
      body: {'answer': answer, 'self_mark': selfMark},
    ),
    id,
  );

  Future<QuizPlay> submitQuiz(
    String token,
    int id, {
    bool aiConsent = false,
  }) async => _quizPlay(
    await _quizRequest(
      token,
      'quiz-attempts/$id/submit',
      body: aiConsent ? {'ai_consent': '1'} : null,
      post: true,
      timeout: const Duration(seconds: 120),
    ),
    id,
  );

  Future<List<LessonNote>> quizSuggested(
    String token,
    int id,
    int question,
  ) async {
    final response = await _quizRequest(
      token,
      'quiz-attempts/$id/questions/$question/suggested',
    );
    return (response['data'] as List)
        .map((f) => LessonNote.fromJson(Map<String, dynamic>.from(f)))
        .toList();
  }

  Future<Uint8List> quizFile(String token, int id, int file) =>
      _download(token, 'quiz-attempts/$id/files/$file');
  Future<Uint8List> streakPdf(String token) => _download(token, 'streak/pdf');

  Future<Uint8List> quizPdf(String token, int id) =>
      _download(token, 'quiz-attempts/$id/pdf');

  Future<QuizPlay> uploadQuizAnswer(
    String token,
    int id,
    int question,
    String name,
    Uint8List bytes,
  ) async {
    if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
      throw const ApiException('Choose a non-empty file up to 10 MB.');
    }
    final request =
        http.MultipartRequest(
            'POST',
            _uri('quiz-attempts/$id/questions/$question/upload'),
          )
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          })
          ..files.add(
            http.MultipartFile.fromBytes('file', bytes, filename: name),
          );
    try {
      final response = await http.Response.fromStream(
        await _client.send(request),
      ).timeout(const Duration(seconds: 60));
      return _quizPlay(_quizResponse(response), id);
    } on TimeoutException {
      throw const ApiException(
        'The upload timed out. Reload to check whether it was saved.',
      );
    } on http.ClientException {
      throw const ApiException('The upload failed. Check your connection.');
    }
  }

  Future<QuizIntroduction> startQuiz(String token, int quizId) async {
    final data = await _request(
      'quizzes/$quizId/attempt',
      token: token,
      post: true,
    );
    final intro = _parseQuizIntroduction(data);
    if (intro.quizId != quizId) {
      throw const ApiException(
        'The learning service returned an unexpected quiz.',
      );
    }
    return intro;
  }

  Future<QuizIntroduction> quizAttempt(String token, int attemptId) async {
    final intro = _parseQuizIntroduction(
      await _request('quiz-attempts/$attemptId', token: token),
    );
    if (intro.id != attemptId) {
      throw const ApiException(
        'The learning service returned an unexpected quiz.',
      );
    }
    return intro;
  }

  QuizIntroduction _parseQuizIntroduction(Map<String, dynamic> data) {
    try {
      return QuizIntroduction.fromJson(data['data'] as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException(
        'The learning service returned an unexpected quiz.',
      );
    }
  }

  Uri quizUrl(String path) {
    if (!RegExp(r'^/member/quiz/[0-9]+/(take|result)$').hasMatch(path)) {
      throw const ApiException('This quiz link is unavailable.');
    }
    return _baseUri().replace(path: path);
  }

  Future<VideoPlayback> video(String token, int videoId) async {
    final data = await _request('videos/$videoId', token: token);
    try {
      return VideoPlayback.fromJson(data['data'] as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException(
        'The learning service returned an unexpected response.',
      );
    }
  }

  Future<VideoDetails> videoDetails(String token, int id) async {
    final data = await _request('videos/$id/details', token: token);
    try {
      return VideoDetails.fromJson(data['data'] as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException(
        'Could not read the video details. Please try again.',
      );
    }
  }

  Future<void> blockVideoAuthor(String token, int id, {int? reviewId}) async {
    await _request(
      'videos/$id/block-author',
      token: token,
      post: true,
      body: {if (reviewId != null) 'review_id': '$reviewId'},
    );
  }

  Future<List<({int id, String name})>> blockedAuthors(String token) async {
    final response = await _request('blocked-authors', token: token);
    try {
      return [
        for (final author in response['data'] as List)
          (id: author['id'] as int, name: author['name'] as String),
      ];
    } catch (_) {
      throw const ApiException(
        'Could not read blocked authors. Please try again.',
      );
    }
  }

  Future<void> unblockAuthor(String token, int id) async {
    await _request('blocked-authors/$id', token: token, delete: true);
  }

  Future<void> reportVideoContent(
    String token,
    int id, {
    required int? reviewId,
    required bool reportAuthor,
    required String reason,
  }) async {
    await _request(
      'videos/$id/report',
      token: token,
      post: true,
      body: {
        if (reviewId != null) 'review_id': '$reviewId',
        'report_author': reportAuthor ? '1' : '0',
        'reason': reason,
      },
    );
  }

  Future<VideoReviewPage> videoReviews(
    String token,
    int id, {
    int page = 1,
  }) async {
    final data = await _request('videos/$id/reviews?page=$page', token: token);
    try {
      return VideoReviewPage.fromJson(data);
    } catch (_) {
      throw const ApiException('Could not read reviews. Please try again.');
    }
  }

  Future<void> submitVideoReview(
    String token,
    int id,
    int rating,
    String text,
  ) async {
    await _request(
      'videos/$id/reviews',
      token: token,
      post: true,
      body: {'rating': '$rating', 'review': text.trim()},
    );
  }

  Future<void> deleteVideoReview(String token, int id, int review) async {
    await _request('videos/$id/reviews/$review', token: token, delete: true);
  }

  Future<Uint8List> videoMaterial(String token, int id, VideoMaterial file) =>
      _download(
        token,
        'videos/$id/materials/${Uri.encodeComponent(file.kind)}/${file.id}',
      );

  Future<Uint8List> note(String token, int objectiveId, int noteId) =>
      _download(token, 'objectives/$objectiveId/notes/$noteId');

  Future<Uint8List> curriculumNote(
    String token,
    String kind,
    int resourceId,
    int noteId,
  ) {
    if (!{'course', 'section', 'chapter'}.contains(kind)) {
      throw const ApiException('These notes are unavailable.');
    }
    return _download(token, 'learning-notes/$kind/$resourceId/$noteId');
  }

  Future<Uint8List> _download(
    String token,
    String path, {
    String failureMessage =
        'These notes could not be downloaded. Please try again.',
  }) async {
    try {
      final response = await _client
          .get(
            _uri(path),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw ApiException(
          'Your session has expired. Please log in again.',
          status: response.statusCode,
        );
      }
      if (response.statusCode != 200) {
        throw ApiException(failureMessage, status: response.statusCode);
      }
      if (response.bodyBytes.isEmpty ||
          response.bodyBytes.length > 20 * 1024 * 1024) {
        throw const ApiException(
          'This document is empty or too large to open.',
        );
      }
      return response.bodyBytes;
    } on TimeoutException {
      throw const ApiException('The download timed out. Please try again.');
    } on http.ClientException {
      throw const ApiException(
        'Cannot download the file. Check your connection.',
      );
    }
  }

  Future<void> logout(String token) async {
    await _request('logout', token: token, post: true);
  }

  void close() => _client.close();
}
