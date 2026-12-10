import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/api_config.dart';
import '../models/curriculum_catalog.dart';
import '../models/mock_data.dart';
import '../models/flashcard_model.dart';
import '../models/static_curriculum.dart';
import 'auth_service.dart';

/// Unified API client for Study Plan, Subjects/Chapters, Progress & Pomodoro,
/// AI Quizzes, Career Pathways, Swipe Flashcards, 1-Tap Cheat Sheets,
/// Oral Viva, Chat History, and Snap-a-Doubt image queries.
class LearningApiService {
  static String get _v1 => ApiConfig.apiV1Url;

  static Future<Map<String, String>> _headers({bool jsonBody = true}) async {
    final headers = <String, String>{};
    if (jsonBody) headers['Content-Type'] = 'application/json';

    final prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('auth_jwt_token');
    if (token == null || token.isEmpty) {
      try {
        token = await FirebaseAuth.instance.currentUser?.getIdToken();
      } catch (_) {}
    }
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  // ── 1. Study Material & Curriculum ──
  static Future<Map<String, dynamic>?> getSubjectsAndPlan() async {
    try {
      final res = await http
          .get(Uri.parse('$_v1/subjects'), headers: await _headers())
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  /// Loads the logged-in student's real enrolled subjects & COMPLETE static NCERT chapter lists
<<<<<<< HEAD
  /// (falling back cleanly to backend chapters / `CurriculumCatalog` for custom subjects).
=======
  /// from `StaticCurriculum` and backend `/api/v1/subjects`, falling back cleanly to
  /// `CurriculumCatalog` so every subject always has at least 10 chapters even offline.
>>>>>>> 609afef8f3720ca8097dd02e1f815d32612cb378
  static Future<({List<String> subjects, Map<String, List<String>> chaptersBySubject})>
      loadStudentSubjectsAndChapters() async {
    final user = AuthService.currentUser;
    final cls = (user?['student_class'] as num?)?.toInt() ?? 10;
    final stream = user?['stream']?.toString();
    final profileSubs = ((user?['subjects'] as List?) ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    List<String> subjects = profileSubs.isNotEmpty
        ? profileSubs
        : StaticCurriculum.defaultSubjects(studentClass: cls, stream: stream);
    final chaptersBySubject = <String, List<String>>{};

    final apiData = await getSubjectsAndPlan();
    final effectiveCls = (apiData?['student_class'] as num?)?.toInt() ?? cls;
    if (apiData != null) {
      final apiSubs = (apiData['subjects'] as List?) ?? [];
      final names = <String>[];
      for (final s in apiSubs.whereType<Map<String, dynamic>>()) {
        final name = (s['name'] ?? '').toString().trim();
        if (name.isEmpty) continue;
        names.add(name);
        final apiChaps = ((s['chapters'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map((c) => (c['title'] ?? '').toString().trim())
            .where((t) => t.isNotEmpty)
            .toList();
        if (apiChaps.isNotEmpty) {
          chaptersBySubject[name] = apiChaps;
        }
      }
      if (names.isNotEmpty) subjects = names;
    }

<<<<<<< HEAD
    // Always supply the COMPLETE static NCERT chapter catalog (10–15 chapters per subject)
=======
    // Supply the COMPLETE static NCERT chapter catalog (10–15 chapters per subject)
    // and ensure every subject always has at least 10 chapters via CurriculumCatalog.
>>>>>>> 609afef8f3720ca8097dd02e1f815d32612cb378
    for (final s in subjects) {
      final staticChaps = StaticCurriculum.getChapters(effectiveCls, s);
      final canon = StaticCurriculum.canonicalSubject(s);
      final hasOfficialStatic =
          (effectiveCls == 12
                  ? StaticCurriculum.class12Chapters.containsKey(canon)
                  : StaticCurriculum.class10Chapters.containsKey(canon)) ||
              StaticCurriculum.class12Chapters.containsKey(canon) ||
              StaticCurriculum.class10Chapters.containsKey(canon);
<<<<<<< HEAD
      if (hasOfficialStatic && staticChaps.isNotEmpty) {
        chaptersBySubject[s] = staticChaps;
      } else {
        chaptersBySubject[s] = CurriculumCatalog.ensureMinimumChapters(
          effectiveCls,
          s,
          chaptersBySubject[s] ?? staticChaps,
          minCount: 10,
        );
      }
=======
      final base = (hasOfficialStatic && staticChaps.isNotEmpty)
          ? staticChaps
          : (chaptersBySubject[s] ?? staticChaps);
      chaptersBySubject[s] = CurriculumCatalog.ensureMinimumChapters(
        effectiveCls,
        s,
        base,
        minCount: 10,
      );
>>>>>>> 609afef8f3720ca8097dd02e1f815d32612cb378
    }

    return (subjects: subjects, chaptersBySubject: chaptersBySubject);
  }

  static Future<bool> updateChapterProgress({
    required String chapterId,
    required String subject,
    required String chapterTitle,
    required double progressPercent,
    bool isWeak = false,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_v1/chapters/$chapterId/progress'),
            headers: await _headers(),
            body: jsonEncode({
              'subject': subject,
              'chapter_title': chapterTitle,
              'progress_percent': progressPercent,
              'is_weak': isWeak,
            }),
          )
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── 2. Progress, Weekly Activity & Pomodoro Session Logging ──
  static Future<ProgressSummary?> getProgressSummary() async {
    try {
      final res = await http
          .get(Uri.parse('$_v1/progress/summary'), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return ProgressSummary.fromJson(jsonDecode(res.body));
      }
    } catch (_) {}
    return null;
  }

  static Future<List<DayActivity>> getWeeklyActivity() async {
    try {
      final res = await http
          .get(Uri.parse('$_v1/progress/weekly-activity'), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final raw = (data['days'] as List?) ?? [];
        return raw.whereType<Map<String, dynamic>>().map(DayActivity.fromJson).toList();
      }
    } catch (_) {}
    return defaultEmptyWeekActivity;
  }

  static Future<Map<String, dynamic>?> getSubjectProgress() async {
    try {
      final res = await http
          .get(Uri.parse('$_v1/progress/subjects'), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> getClassQuizLeaderboard() async {
    try {
      final res = await http
          .get(Uri.parse('$_v1/progress/quiz-leaderboard'), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  static Future<List<Map<String, dynamic>>> getWeakChapters() async {
    try {
      final res = await http
          .get(Uri.parse('$_v1/progress/weak-chapters'), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return ((data['weak_chapters'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>?> logStudySession({
    required String subject,
    String? topic,
    required int durationMinutes,
    String sessionType = 'pomodoro',
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_v1/progress/log-session'),
            headers: await _headers(),
            body: jsonEncode({
              'subject': subject,
              'topic': topic,
              'duration_minutes': durationMinutes,
              'session_type': sessionType,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  // ── 3. Settings Sync (buddy_tone, daily_goal_minutes, reminder_time, exam_target_date) ──
  static Future<bool> syncUserSettings(Map<String, dynamic> payload) async {
    try {
      final res = await http
          .put(
            Uri.parse('$_v1/user/settings'),
            headers: await _headers(),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── 4. AI Chat History & Snap-a-Doubt Multimodal Vision ──
  static Future<List<Map<String, dynamic>>> getChatHistory({int limit = 30}) async {
    try {
      final res = await http
          .get(Uri.parse('$_v1/chat/history?limit=$limit'), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return ((data['history'] as List?) ?? []).whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>?> solveImageDoubt({
    required Uint8List imageBytes,
    required String fileName,
    String question = 'Please solve this question step-by-step and explain clearly.',
    String subject = 'General',
    String language = 'en',
  }) async {
    try {
      final uri = Uri.parse('$_v1/chat/image-doubt');
      final req = http.MultipartRequest('POST', uri);
      final hdrs = await _headers(jsonBody: false);
      req.headers.addAll(hdrs);
      req.fields['question'] = question;
      req.fields['subject'] = subject;
      req.fields['language'] = language;

      final ext = fileName.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
      req.files.add(
        http.MultipartFile.fromBytes(
          'file',
          imageBytes,
          filename: fileName,
          contentType: MediaType('image', ext),
        ),
      );
      final streamed = await req.send().timeout(const Duration(seconds: 45));
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode == 200) {
        return jsonDecode(body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  // ── 5. Chapter Quizzes ──
  static Future<List<QuizQuestion>> generateQuiz({
    required String subject,
    required String chapter,
    int numQuestions = 5,
    String difficulty = 'medium',
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_v1/quiz/generate'),
            headers: await _headers(),
            body: jsonEncode({
              'subject': subject,
              'chapter': chapter,
              'num_questions': numQuestions,
              'difficulty': difficulty,
            }),
          )
          .timeout(const Duration(seconds: 35));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final raw = (data['questions'] as List?) ?? [];
        return raw.whereType<Map<String, dynamic>>().map(QuizQuestion.fromJson).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>?> submitQuiz({
    required String subject,
    required String chapter,
    required List<Map<String, dynamic>> answers,
    int? totalQuestions,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_v1/quiz/submit'),
            headers: await _headers(),
            body: jsonEncode({
              'subject': subject,
              'chapter': chapter,
              'answers': answers,
              if (totalQuestions != null) 'total_questions': totalQuestions,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  // ── 6. Career Explorer & Aptitude Quiz ──
  static Future<List<Map<String, dynamic>>> getCareers({String? stream, String? query}) async {
    try {
      final params = <String, String>{};
      if (stream != null && stream.isNotEmpty) params['stream'] = stream;
      if (query != null && query.isNotEmpty) params['q'] = query;
      final uri = Uri.parse('$_v1/careers').replace(queryParameters: params.isEmpty ? null : params);
      final res = await http.get(uri, headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return ((data['careers'] as List?) ?? []).whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<List<Map<String, dynamic>>> submitCareerQuiz({
    required List<String> interests,
    String? stream,
    List<String> strongSubjects = const [],
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_v1/career-quiz/submit'),
            headers: await _headers(),
            body: jsonEncode({
              'interests': interests,
              'stream': stream,
              'strong_subjects': strongSubjects,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return ((data['top_recommendations'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
      }
    } catch (_) {}
    return [];
  }

  // ── 7. Swipe Flashcards ──
  static Future<FlashcardDeck?> generateFlashcards({
    required String subject,
    required String chapter,
    String cardType = 'Mixed',
    int count = 10,
    bool forceRefresh = false,
  }) async {
    try {
      final studentClass =
          (AuthService.currentUser?['student_class'] as num?)?.toInt() ?? 10;
      final res = await http
          .post(
            Uri.parse('$_v1/flashcards/generate'),
            headers: await _headers(),
            body: jsonEncode({
              'subject': subject,
              'chapter': chapter,
              'card_type': cardType,
              'count': count,
              'force_refresh': forceRefresh,
              'student_class': studentClass,
            }),
          )
          .timeout(const Duration(seconds: 35));
      if (res.statusCode == 200) {
        return FlashcardDeck.fromJson(jsonDecode(res.body));
      }
    } catch (_) {}
    return null;
  }

  static Future<List<FlashcardDeck>> getSavedFlashcardDecks() async {
    try {
      final res = await http
          .get(Uri.parse('$_v1/flashcards/decks'), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return ((data['decks'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(FlashcardDeck.fromJson)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<bool> saveFlashcardProgress({
    required String deckId,
    required int masteredCount,
    required int reviseCount,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_v1/flashcards/progress'),
            headers: await _headers(),
            body: jsonEncode({
              'deck_id': deckId,
              'mastered_count': masteredCount,
              'revise_count': reviseCount,
            }),
          )
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── 8. 1-Tap Chapter Cheat Sheet ──
  static Future<CheatSheetModel?> generateCheatSheet({
    required String subject,
    required String chapter,
    bool forceRefresh = false,
  }) async {
    try {
      final studentClass =
          (AuthService.currentUser?['student_class'] as num?)?.toInt() ?? 10;
      final res = await http
          .post(
            Uri.parse('$_v1/revision/cheat-sheet'),
            headers: await _headers(),
            body: jsonEncode({
              'subject': subject,
              'chapter': chapter,
              'force_refresh': forceRefresh,
              'student_class': studentClass,
            }),
          )
          .timeout(const Duration(seconds: 35));
      if (res.statusCode == 200) {
        return CheatSheetModel.fromApi(jsonDecode(res.body));
      }
    } catch (_) {}
    return null;
  }

  static Future<List<CheatSheetModel>> getSavedCheatSheets() async {
    try {
      final res = await http
          .get(Uri.parse('$_v1/revision/saved'), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return ((data['cheat_sheets'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(CheatSheetModel.fromApi)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  // ── 9. "Teach Buddy" Oral Viva ──
  static Future<Map<String, dynamic>?> sendVivaTurn({
    required String subject,
    required String topic,
    required String studentAnswer,
    required List<Map<String, String>> history,
    String language = 'hinglish',
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_v1/viva/turn'),
            headers: await _headers(),
            body: jsonEncode({
              'subject': subject,
              'topic': topic,
              'student_answer': studentAnswer,
              'history': history,
              'language': language,
            }),
          )
          .timeout(const Duration(seconds: 25));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  static Future<VivaScorecard?> evaluateViva({
    required String subject,
    required String topic,
    required String transcript,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_v1/viva/evaluate'),
            headers: await _headers(),
            body: jsonEncode({
              'subject': subject,
              'topic': topic,
              'transcript': transcript,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (res.statusCode == 200) {
        return VivaScorecard.fromJson(jsonDecode(res.body));
      }
    } catch (_) {}
    return null;
  }
}
