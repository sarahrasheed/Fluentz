// daily_challenge_provider.dart
import 'package:flutter/material.dart';
import '../models/challenge.dart';
import '../models/question.dart';
import '../services/daily_challenge_api.dart';

// -------------------------
// Question State (per question_id)
// -------------------------
class QuestionState {
  int attempts;
  bool locked;

  /// ✅ nullable: null = not answered yet
  bool? isCorrect;

  bool revealAnswer;
  String? correctAnswer;
  int earnedPoints;
  String? lastAnswer;

  QuestionState({
    this.attempts = 0,
    this.locked = false,
    this.isCorrect,
    this.revealAnswer = false,
    this.correctAnswer,
    this.earnedPoints = 0,
    this.lastAnswer,
  });

  QuestionState copyWith({
    int? attempts,
    bool? locked,
    bool? isCorrect,
    bool? revealAnswer,
    String? correctAnswer,
    int? earnedPoints,
    String? lastAnswer,
  }) {
    return QuestionState(
      attempts: attempts ?? this.attempts,
      locked: locked ?? this.locked,
      // ✅ false لازم تنحفظ، فقط null يعني "خلي القديمة"
      isCorrect: isCorrect ?? this.isCorrect,
      revealAnswer: revealAnswer ?? this.revealAnswer,
      correctAnswer: correctAnswer ?? this.correctAnswer,
      earnedPoints: earnedPoints ?? this.earnedPoints,
      lastAnswer: lastAnswer ?? this.lastAnswer,
    );
  }
}

// -------------------------
// Calendar Day Model
// -------------------------
class CalendarDay {
  final String status; // active/completed/missed/empty
  final int score;
  final int totalQuestions;

  CalendarDay({
    required this.status,
    required this.score,
    required this.totalQuestions,
  });

  factory CalendarDay.fromJson(Map<String, dynamic> json) {
    return CalendarDay(
      status: (json["status"] ?? "empty").toString(),
      score: (json["score"] ?? 0) is int ? (json["score"] as int) : 0,
      totalQuestions: (json["total_questions"] ?? json["total"] ?? 0) is int
          ? (json["total_questions"] ?? json["total"] ?? 0) as int
          : 0,
    );
  }
}

class DailyChallengeProvider extends ChangeNotifier {
  final DailyChallengeApi _api = DailyChallengeApi();

  /// ✅ userId صار مطلوب (مش ثابت 26)
  final String userId;

  DailyChallengeProvider({required this.userId});

  Challenge? challenge;
  int currentIndex = 0;
  bool isLoading = false;

  // calendar loading (separate)
  bool isCalendarLoading = false;

  // ✅ ONLY ONE uiLang (لا تكرار)
  String uiLang = "en";

  // ✅ supported UI langs (بديل DCStrings.supported)
  static const Set<String> _supportedLangs = {"en", "ar", "fr", "es", "de", "tr"};

  // ✅ state per question_id
  final Map<String, QuestionState> _qState = {};

  // ✅ calendar map (normalized DateTime keys)
  final Map<DateTime, CalendarDay> calendarDays = {};

  // -------------------------
  // Helpers
  // -------------------------
  DateTime _normDay(DateTime d) => DateTime(d.year, d.month, d.day);

  String _normalizeUiLang(String? lang) {
    final l = (lang ?? "en").toLowerCase().trim();
    return _supportedLangs.contains(l) ? l : "en";
  }

  // -------------------------
  // Load today's challenge + hydrate states + calendar
  // -------------------------
  Future<void> loadChallenge() async {
    isLoading = true;
    notifyListeners();

    try {
      final response = await _api.getTodayChallenge(userId);
      final data = Map<String, dynamic>.from(response.data);

      challenge = Challenge.fromJson(data);

      // ✅ استنتاج لغة الواجهة من لغة أول سؤال (إن وُجد)
      final inferredLang =
      (challenge != null && challenge!.questions.isNotEmpty)
          ? challenge!.questions.first.language
          : "en";

      uiLang = _normalizeUiLang(inferredLang);

      // reset
      currentIndex = 0;
      _qState.clear();

      // init state for each question
      for (final q in challenge!.questions) {
        _qState[q.questionId] = QuestionState();
      }

      // ✅ hydrate from progress.answers (if exists)
      final progress = data['progress'];
      final answers = (progress is Map && progress['answers'] is List)
          ? List<Map<String, dynamic>>.from(progress['answers'])
          : <Map<String, dynamic>>[];

      for (final a in answers) {
        final qid = a['question_id']?.toString();
        if (qid == null) continue;
        if (!_qState.containsKey(qid)) continue;

        final st = _qState[qid]!;
        _qState[qid] = st.copyWith(
          attempts: (a['attempts'] is int) ? a['attempts'] as int : st.attempts,
          locked: a['locked'] == true,
          isCorrect: a.containsKey('is_correct')
              ? (a['is_correct'] == true)
              : st.isCorrect,
          earnedPoints: (a['earned_points'] is int)
              ? a['earned_points'] as int
              : st.earnedPoints,
          lastAnswer: a['last_answer']?.toString(),
        );
      }

      // ✅ load calendar for last 3 months
      await loadCalendar(months: 3);
    } catch (e) {
      challenge = null;
      debugPrint("Error loading challenge: $e");
    }

    isLoading = false;
    notifyListeners();
  }

  // -------------------------
  // Load calendar (last N months)
  // -------------------------
  Future<void> loadCalendar({int months = 3}) async {
    isCalendarLoading = true;
    notifyListeners();

    try {
      final res = await _api.getCalendar(userId, months: months);
      final data = Map<String, dynamic>.from(res.data);

      calendarDays.clear();
      final List days = (data["days"] as List? ?? []);

      for (final d in days) {
        final m = Map<String, dynamic>.from(d);
        final dateStr = (m["date"] ?? "").toString(); // YYYY-MM-DD
        if (dateStr.isEmpty) continue;

        final dt = DateTime.parse(dateStr);
        final key = _normDay(dt);

        calendarDays[key] = CalendarDay.fromJson(m);
      }
    } catch (e) {
      debugPrint("Error loading calendar: $e");
    }

    isCalendarLoading = false;
    notifyListeners();
  }

  // -------------------------
  // Current question
  // -------------------------
  Question? get currentQuestion {
    if (challenge == null) return null;
    if (currentIndex >= challenge!.questions.length) return null;
    return challenge!.questions[currentIndex];
  }

  QuestionState? get currentQuestionState {
    final q = currentQuestion;
    if (q == null) return null;
    return _qState[q.questionId];
  }

  // -------------------------
  // Progress
  // -------------------------
  int get totalQuestions => challenge?.questions.length ?? 0;

  int get answeredCount {
    if (_qState.isEmpty) return 0;
    return _qState.values.where((s) => s.locked).length;
  }

  bool get allLocked =>
      _qState.isNotEmpty && _qState.values.every((s) => s.locked);

  // -------------------------
  // Answer current (attempt 1/2) + update provider state
  // -------------------------
  Future<QuestionState?> answerCurrent(String answer) async {
    final q = currentQuestion;
    if (q == null) return null;

    final st = _qState[q.questionId] ?? QuestionState();

    // if locked locally, don't call API
    if (st.locked) return st;

    try {
      final response = await _api.answerQuestion(userId, q.questionId, answer);
      final data = Map<String, dynamic>.from(response.data);

      final updated = st.copyWith(
        attempts: (data['attempts'] is int) ? data['attempts'] as int : st.attempts,
        locked: data['locked'] == true,
        isCorrect: data.containsKey('is_correct')
            ? (data['is_correct'] == true)
            : st.isCorrect,
        revealAnswer: data['reveal_answer'] == true,
        correctAnswer: data['correct_answer']?.toString(),
        earnedPoints: (data['earned_points'] is int)
            ? data['earned_points'] as int
            : st.earnedPoints,
        lastAnswer: answer,
      );

      _qState[q.questionId] = updated;
      notifyListeners();
      return updated;
    } catch (e) {
      debugPrint("Error answering question: $e");
      rethrow;
    }
  }

  // -------------------------
  // Next / go to next unlocked
  // -------------------------
  void nextQuestion() {
    if (challenge == null) return;
    if (currentIndex < challenge!.questions.length - 1) {
      currentIndex++;
      notifyListeners();
    }
  }

  void goToNextUnlocked() {
    if (challenge == null) return;

    // from next
    for (int i = currentIndex + 1; i < challenge!.questions.length; i++) {
      final q = challenge!.questions[i];
      final st = _qState[q.questionId];
      if (st != null && !st.locked) {
        currentIndex = i;
        notifyListeners();
        return;
      }
    }

    // wrap
    for (int i = 0; i < challenge!.questions.length; i++) {
      final q = challenge!.questions[i];
      final st = _qState[q.questionId];
      if (st != null && !st.locked) {
        currentIndex = i;
        notifyListeners();
        return;
      }
    }
  }

  // -------------------------
  // Submit
  // -------------------------
  Future<Map<String, dynamic>> submit() async {
    final response = await _api.submitChallenge(userId);
    final data = Map<String, dynamic>.from(response.data);

    // ✅ refresh local state (status + calendar + score)
    await loadChallenge();

    return data;
  }

  // -------------------------
  // Countdown text
  // -------------------------
  String timeLeftText() {
    if (challenge == null) return "--:--";
    try {
      final exp = DateTime.parse(challenge!.expiresAt); // ✅ no toLocal()
      final now = DateTime.now();
      final diff = exp.difference(now);

      if (diff.isNegative) return "Expired";

      final hours = diff.inHours;
      final minutes = diff.inMinutes.remainder(60);
      final seconds = diff.inSeconds.remainder(60);

      if (hours > 0) return "${hours}h ${minutes}m";
      return "${minutes}m ${seconds}s";
    } catch (_) {
      return "--:--";
    }
  }
}