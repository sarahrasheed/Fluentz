import 'package:flutter/material.dart';
import '../../models/games_api.dart';
import '../../models/games_models.dart';

class BuildSentenceController extends ChangeNotifier {
  final GamesApi _api = GamesApi();

  BuildSentenceQuestion? question;

  List<String> wordBank = [];
  List<String> selectedTokens = [];

  int attemptNo = 1;
  int maxAttempts = 3;

  bool loading = false;
  bool submitting = false;

  BuildSentenceResult? lastResult;
  String? errorMessage;

  final List<String> hintsUsed = [];
  DateTime? _startTime;

  bool gaveUpThisQuestion = false;
  int lastAttemptUsed = 0;

  HintResponse? lastHint;
  String? revealedAnswer;

  bool get hasQuestion => question != null;
  bool get canSubmit => selectedTokens.isNotEmpty && !submitting;
  bool get hasAttemptsLeft => attemptNo <= maxAttempts;
  bool get isQuestionSolved => lastResult?.isCorrect == true;
  bool get isQuestionFinished => isQuestionSolved || !hasAttemptsLeft;
  bool get hasFeedback => lastResult != null || errorMessage != null;

  int get timeSpentSec {
    if (_startTime == null) return 0;
    return DateTime.now().difference(_startTime!).inSeconds;
  }

  Future<void> loadNextQuestion({
    required String userId,
    String? excludeIds,
  }) async {
    loading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final q = await _api.getNextBuildSentence(
        userId: userId,
        excludeIds: excludeIds,
      );

      question = q;
      wordBank = List<String>.from(q.shuffledTokens);
      selectedTokens = [];
      attemptNo = 1;
      maxAttempts = q.maxAttempts;
      lastResult = null;
      hintsUsed.clear();
      _startTime = DateTime.now();

      gaveUpThisQuestion = false;
      lastAttemptUsed = 0;
      lastHint = null;
      revealedAnswer = null;
      errorMessage = null;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void selectToken(String token) {
    _clearFeedback();
    final index = wordBank.indexOf(token);
    if (index == -1) return;

    wordBank.removeAt(index);
    selectedTokens.add(token);
    notifyListeners();
  }

  void unselectToken(String token) {
    _clearFeedback();
    final index = selectedTokens.lastIndexOf(token);
    if (index == -1) return;

    selectedTokens.removeAt(index);
    wordBank.add(token);
    notifyListeners();
  }

  void clearSelection() {
    _clearFeedback();
    if (selectedTokens.isEmpty) return;

    wordBank.addAll(selectedTokens);
    selectedTokens.clear();
    notifyListeners();
  }

  Future<void> useHint({
    required String userId,
    required String hintType,
  }) async {
    if (question == null) return;
    if (isQuestionFinished) return;

    try {
      final res = await _api.getHint(
        userId: userId,
        questionId: question!.questionId,
        hintType: hintType,
      );

      lastHint = res;

      if (!hintsUsed.contains(hintType)) {
        hintsUsed.add(hintType);
      }

      if (hintType == 'reveal_first' &&
          res.firstToken != null &&
          res.firstToken!.isNotEmpty) {
        final first = res.firstToken!;

        final bankIndex = wordBank.indexOf(first);
        if (bankIndex != -1) {
          wordBank.removeAt(bankIndex);
        }

        if (!selectedTokens.contains(first)) {
          selectedTokens.insert(0, first);
        }
      }

      if (res.removeToken != null) {
        wordBank.remove(res.removeToken);
      }

      if (res.correctSentence != null) {
        revealedAnswer = res.correctSentence;
      }

      errorMessage = null;
      notifyListeners();
    } catch (e) {
      errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> submit({
    required String userId,
  }) async {
    if (question == null || submitting) return;
    if (!hasAttemptsLeft) return;

    submitting = true;
    errorMessage = null;
    notifyListeners();

    try {
      final result = await _api.submitBuildSentence(
        userId: userId,
        questionId: question!.questionId,
        selectedTokens: selectedTokens,
        attemptNo: attemptNo,
        timeSpentSec: timeSpentSec,
      );

      lastResult = result;
      lastAttemptUsed = attemptNo;

      if (!result.isCorrect) {
        attemptNo += 1;
      }
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  Future<void> giveUp({
    required String userId,
  }) async {
    if (question == null || submitting) return;

    submitting = true;
    errorMessage = null;
    notifyListeners();

    try {
      final res = await _api.giveUp(
        userId: userId,
        questionId: question!.questionId,
        attemptNo: attemptNo,
        timeSpentSec: timeSpentSec,
        hintsUsed: List<String>.from(hintsUsed),
      );

      lastAttemptUsed = attemptNo;
      gaveUpThisQuestion = true;
      attemptNo = maxAttempts + 1;

      lastResult = BuildSentenceResult(
        isCorrect: false,
        pointsEarned: 0,
        correctSentence: res.correctSentence,
        userSentence: '',
      );
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  void reset() {
    question = null;
    wordBank = [];
    selectedTokens = [];
    attemptNo = 1;
    maxAttempts = 3;
    loading = false;
    submitting = false;
    lastResult = null;
    errorMessage = null;
    hintsUsed.clear();
    _startTime = null;
    gaveUpThisQuestion = false;
    lastAttemptUsed = 0;
    lastHint = null;
    revealedAnswer = null;
    notifyListeners();
  }

  void _clearFeedback() {
    if (lastResult != null || errorMessage != null) {
      lastResult = null;
      errorMessage = null;
      notifyListeners();
    }
  }
}