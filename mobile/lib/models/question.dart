//question.dart
class Question {
  final String questionId;
  final String questionType;
  final String language;
  final String prompt;
  final List<String> options;
  final Map<String, dynamic>? meta;



  final String? correctAnswer;

  Question({
    required this.questionId,
    required this.questionType,
    required this.language,
    required this.prompt,
    required this.options,
    this.correctAnswer,
    this.meta,

  });

  factory Question.fromJson(Map<String, dynamic> json) {
    return Question(
      questionId: json['question_id']?.toString() ?? '',
      questionType: json['question_type']?.toString() ?? '',
      language: json['language']?.toString() ?? 'en',
      prompt: json['prompt']?.toString() ?? '',
      meta: json['meta'] is Map ? Map<String, dynamic>.from(json['meta']) : null,



      options: json['options'] is List
          ? List<String>.from(
        json['options'].map((e) => e.toString()),
      )
          : <String>[],

      // ⚠️ خليها nullable
      correctAnswer: json['correct_answer']?.toString(),
    );
  }

  // Helpers (مفيدة جدًا بالـUI)
  bool get isFillBlank => questionType == "fill_blank";
  bool get isMCQ => questionType == "mcq_word" || questionType == "mcq_sentence";
}
