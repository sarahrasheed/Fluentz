//lib/games/listen_select/listen_select_controller.dart
import 'package:flutter/material.dart';
import '../../models/games_api.dart';
import '../../models/games_models.dart';

class ListenSelectController extends ChangeNotifier {
  final GamesApi _api = GamesApi();

  // ====== State ======
  ListenSelectQuestion? question;

  int? selectedIndex;
  int attemptNo = 1;
  int maxAttempts = 3;

  bool loading = false;
  bool submitting = false;

  ListenSelectResult? lastResult;
  String? errorMessage;

  final List<String> hintsUsed = [];
  DateTime? _startTime;

  bool gaveUpThisQuestion = false;
  int lastAttemptUsed = 0;

  // (optional) if you later implement hints like show_answer
  ListenSelectOption? revealedCorrectOption;

  // ====== Helpers ======
  bool get hasQuestion => question != null;
  bool get hasSelection => selectedIndex != null;
  bool get hasAttemptsLeft => attemptNo <= maxAttempts;

  int get timeSpentSec {
    if (_startTime == null) return 0;
    return DateTime.now().difference(_startTime!).inSeconds;
  }

  // ====== Load Question ======
  Future<void> loadNextQuestion({required String userId, String? excludeIds}) async {
    loading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final q = await _api.getNextListenSelect(userId: userId, excludeIds: excludeIds);
      question = q;
      selectedIndex = null;
      attemptNo = 1;
      maxAttempts = q.maxAttempts;

      lastResult = null;
      hintsUsed.clear();
      _startTime = DateTime.now();

      gaveUpThisQuestion = false;
      lastAttemptUsed = 0;
      revealedCorrectOption = null;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  // ====== Select Option ======
  void selectOption(int index) {
    _clearFeedback();
    if (question == null) return;
    if (index < 0 || index >= question!.options.length) return;
    selectedIndex = index;
    notifyListeners();
  }

  void clearSelection() {
    _clearFeedback();
    selectedIndex = null;
    notifyListeners();
  }

  // ====== Submit ======
  Future<void> submit({required String userId}) async {
    if (question == null || submitting) return;
    if (!hasAttemptsLeft) return;
    if (selectedIndex == null) return;

    submitting = true;
    errorMessage = null;
    notifyListeners();

    try {
      final result = await _api.submitListenSelect(
        userId: userId,
        questionId: question!.questionId,
        selectedIndex: selectedIndex!,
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

  // ====== Give Up ======
  Future<void> giveUp({required String userId}) async {
    if (question == null) return;

    submitting = true;
    errorMessage = null;
    notifyListeners();

    try {
      final res = await _api.giveUpListenSelect(
        userId: userId,
        questionId: question!.questionId,
        attemptNo: attemptNo,
        timeSpentSec: timeSpentSec,
        hintsUsed: List.from(hintsUsed),
      );

      lastAttemptUsed = attemptNo;
      gaveUpThisQuestion = true;

      attemptNo = maxAttempts + 1;

      // build a "result-like" state so UI can show correct answer
      revealedCorrectOption = res.correctOption;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  // ====== Reset ======
  void reset() {
    question = null;
    selectedIndex = null;
    attemptNo = 1;
    maxAttempts = 3;
    lastResult = null;
    errorMessage = null;
    hintsUsed.clear();
    _startTime = null;

    gaveUpThisQuestion = false;
    lastAttemptUsed = 0;
    revealedCorrectOption = null;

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