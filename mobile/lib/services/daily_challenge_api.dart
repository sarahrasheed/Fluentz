//daily_challenge_api.dart
import 'package:dio/dio.dart';

class DailyChallengeApi {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: "http://10.0.2.2:8000",
      headers: {"Content-Type": "application/json"},
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );

  Future<Response> getTodayChallenge(String userId) async {
    try {
      return await _dio.get("/daily-challenges/$userId/today");
    } on DioException catch (e) {
      throw _prettyError(e);
    }
  }

  Future<Response> answerQuestion(String userId, String questionId, String answer) async {
    try {
      return await _dio.post(
        "/daily-challenges/$userId/answer",
        data: {
          "question_id": questionId,
          "answer": answer,
        },
      );
    } on DioException catch (e) {
      throw _prettyError(e);
    }
  }

  Future<Response> submitChallenge(String userId) async {
    try {
      return await _dio.post("/daily-challenges/$userId/submit");
    } on DioException catch (e) {
      throw _prettyError(e);
    }
  }

  Future<Response> getCalendar(String userId, {int months = 3}) async {
    try {
      return await _dio.get(
        "/daily-challenges/$userId/calendar",
        queryParameters: {"months": months},
      );
    } on DioException catch (e) {
      throw _prettyError(e);
    }
  }



  Exception _prettyError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    // الباك إند تبع FastAPI غالبًا يرجّع {detail: "..."}
    String msg = "Network error";
    if (data is Map && data["detail"] != null) {
      msg = data["detail"].toString();
    } else if (e.message != null) {
      msg = e.message!;
    }

    return Exception(status != null ? "[$status] $msg" : msg);
  }

}
