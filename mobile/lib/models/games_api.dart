//lib/games/core/games_api.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import '../models/games_models.dart';

class GamesApi {
  static const String baseUrl = 'http://10.0.2.2:8000';
  static const Duration _timeout = Duration(seconds: 10);

  Map<String, String> _headers() => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Exception _apiError(int status, dynamic decoded, String rawBody) {
    final detail = (decoded is Map && decoded['detail'] != null)
        ? decoded['detail'].toString()
        : rawBody;
    return Exception('API $status: $detail');
  }

  Exception _networkError(Object e) {
    if (e is TimeoutException) {
      return Exception('Request timed out. Please try again.');
    }
    if (e is SocketException) {
      return Exception('Cannot reach server. Check internet or backend is running.');
    }
    return Exception('Network error: $e');
  }
  Future<BuildSentenceQuestion> getNextBuildSentence({
    required String userId,
    String? excludeIds,
  }) async {
    final uri = Uri.parse('$baseUrl/games/build-sentence/next').replace(
      queryParameters: {
        'user_id': userId,
        if (excludeIds != null && excludeIds.isNotEmpty) 'exclude_ids': excludeIds,
      },
    );

    final res = await http.get(uri, headers: _headers());
    final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return BuildSentenceQuestion.fromJson(decoded as Map<String, dynamic>);
    }
    throw _apiError(res.statusCode, decoded, res.body);
  }

  Future<HintResponse> getHint({
    required String userId,
    required String questionId,
    required String hintType,
  }) async {
    final url = Uri.parse('$baseUrl/games/build-sentence/hint').replace(
      queryParameters: {
        'user_id': userId,
        'question_id': questionId,
        'hint_type': hintType,
      },
    );

    try {
      final res = await http.get(url, headers: _headers()).timeout(_timeout);
      final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return HintResponse.fromJson(decoded as Map<String, dynamic>);
      }
      throw _apiError(res.statusCode, decoded, res.body);
    } catch (e) {
      throw _networkError(e);
    }
  }

  Future<BuildSentenceResult> submitBuildSentence({
    required String userId,
    required String questionId,
    required List<String> selectedTokens,
    required int attemptNo,
    required int timeSpentSec,
  }) async {
    final url = Uri.parse('$baseUrl/games/build-sentence/submit');
    final body = {
      'user_id': userId,
      'question_id': questionId,
      'selected_tokens': selectedTokens,
      'attempt_no': attemptNo,
      'time_spent_sec': timeSpentSec,
    };

    try {
      final res = await http
          .post(url, headers: _headers(), body: jsonEncode(body))
          .timeout(_timeout);
      final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return BuildSentenceResult.fromJson(decoded as Map<String, dynamic>);
      }
      throw _apiError(res.statusCode, decoded, res.body);
    } catch (e) {
      throw _networkError(e);
    }
  }

  Future<GiveUpResponse> giveUp({
    required String userId,
    required String questionId,
    required int attemptNo,
    required int timeSpentSec,
    required List<String> hintsUsed,
  }) async {
    final url = Uri.parse('$baseUrl/games/build-sentence/give-up');
    final body = {
      'user_id': userId,
      'question_id': questionId,
      'attempt_no': attemptNo,
      'time_spent_sec': timeSpentSec,
      'hints_used': hintsUsed,
    };

    try {
      final res = await http
          .post(url, headers: _headers(), body: jsonEncode(body))
          .timeout(_timeout);
      final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return GiveUpResponse.fromJson(decoded as Map<String, dynamic>);
      }
      throw _apiError(res.statusCode, decoded, res.body);
    } catch (e) {
      throw _networkError(e);
    }
  }
  Future<ListenSelectQuestion> getNextListenSelect({
    required String userId,
    String? excludeIds,
  }) async {
    final uri = Uri.parse('$baseUrl/games/listen-select/next').replace(
      queryParameters: {
        'user_id': userId,
        if (excludeIds != null && excludeIds.isNotEmpty) 'exclude_ids': excludeIds,
      },
    );

    try {
      final res = await http.get(uri, headers: _headers()).timeout(_timeout);
      final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return ListenSelectQuestion.fromJson(decoded as Map<String, dynamic>);
      }
      throw _apiError(res.statusCode, decoded, res.body);
    } catch (e) {
      throw _networkError(e);
    }
  }

  Future<ListenSelectResult> submitListenSelect({
    required String userId,
    required String questionId,
    required int selectedIndex,
    required int attemptNo,
    required int timeSpentSec,
  }) async {
    final url = Uri.parse('$baseUrl/games/listen-select/submit');
    final body = {
      'user_id': userId,
      'question_id': questionId,
      'selected_index': selectedIndex,
      'attempt_no': attemptNo,
      'time_spent_sec': timeSpentSec,
    };

    try {
      final res = await http
          .post(url, headers: _headers(), body: jsonEncode(body))
          .timeout(_timeout);
      final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return ListenSelectResult.fromJson(decoded as Map<String, dynamic>);
      }
      throw _apiError(res.statusCode, decoded, res.body);
    } catch (e) {
      throw _networkError(e);
    }
  }

  Future<ListenSelectGiveUpResponse> giveUpListenSelect({
    required String userId,
    required String questionId,
    required int attemptNo,
    required int timeSpentSec,
    required List<String> hintsUsed,
  }) async {
    final url = Uri.parse('$baseUrl/games/listen-select/give-up');
    final body = {
      'user_id': userId,
      'question_id': questionId,
      'attempt_no': attemptNo,
      'time_spent_sec': timeSpentSec,
      'hints_used': hintsUsed,
    };

    try {
      final res = await http
          .post(url, headers: _headers(), body: jsonEncode(body))
          .timeout(_timeout);
      final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return ListenSelectGiveUpResponse.fromJson(decoded as Map<String, dynamic>);
      }
      throw _apiError(res.statusCode, decoded, res.body);
    } catch (e) {
      throw _networkError(e);
    }
  }

}