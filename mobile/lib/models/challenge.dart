//challenge.dart
import 'question.dart';

class Challenge {
  final String status;
  final String expiresAt;
  final List<Question> questions;
  final int score; // مجموع النقاط الحالية

  Challenge({
    required this.status,
    required this.expiresAt,
    required this.questions,
    required this.score,
  });

  factory Challenge.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'];
    final progress = json['progress'] ?? {};

    return Challenge(
      status: (json['status'] ?? 'active').toString(),
      expiresAt: (json['expires_at'] ?? '').toString(),
      score: progress['score'] is int ? progress['score'] : 0,
      questions: rawQuestions is List
          ? rawQuestions.map((q) => Question.fromJson(q)).toList()
          : <Question>[],
    );
  }

  bool get isActive => status == 'active';
  bool get isCompleted => status == 'completed';
  bool get isEmpty => status == 'empty';
}

