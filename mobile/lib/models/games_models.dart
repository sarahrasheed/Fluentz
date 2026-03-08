//lib/games/core/games_models.dart
class BuildSentenceQuestion {
  final String questionId;
  final String cefrLevel;
  final String languageCode;
  final String prompt;
  final List<String> shuffledTokens;
  final int maxAttempts;
  final List<String> hints;

  BuildSentenceQuestion({
    required this.questionId,
    required this.cefrLevel,
    required this.languageCode,
    required this.prompt,
    required this.shuffledTokens,
    required this.maxAttempts,
    required this.hints,
  });

  factory BuildSentenceQuestion.fromJson(Map<String, dynamic> json) {
    return BuildSentenceQuestion(
      questionId: json['question_id'] as String,
      cefrLevel: json['cefr_level'] as String,
      languageCode: json['language_code'] as String,
      prompt: (json['prompt'] ?? '').toString(),
      shuffledTokens: (json['shuffled_tokens'] as List).map((e) => e.toString()).toList(),
      maxAttempts: (json['max_attempts'] as num).toInt(),
      hints: (json['hints'] as List).map((e) => e.toString()).toList(),
    );
  }
}

class BuildSentenceResult {
  final bool isCorrect;
  final int pointsEarned;
  final String correctSentence;
  final String userSentence;

  BuildSentenceResult({
    required this.isCorrect,
    required this.pointsEarned,
    required this.correctSentence,
    required this.userSentence,
  });

  factory BuildSentenceResult.fromJson(Map<String, dynamic> json) {
    return BuildSentenceResult(
      isCorrect: json['is_correct'] as bool,
      pointsEarned: (json['points_earned'] as num).toInt(),
      correctSentence: (json['correct_sentence'] ?? '').toString(),
      userSentence: (json['user_sentence'] ?? '').toString(),
    );
  }
}

class HintResponse {
  final String hintType;
  final String? firstToken;
  final String? removeToken;
  final String? correctSentence;

  HintResponse({
    required this.hintType,
    this.firstToken,
    this.removeToken,
    this.correctSentence,
  });

  factory HintResponse.fromJson(Map<String, dynamic> json) {
    return HintResponse(
      hintType: (json['hint_type'] ?? '').toString(),
      firstToken: json['first_token']?.toString(),
      removeToken: json['remove_token']?.toString(),
      correctSentence: json['correct_sentence']?.toString(),
    );
  }
}
class GiveUpResponse {
  final String status;
  final String correctSentence;

  GiveUpResponse({required this.status, required this.correctSentence});

  factory GiveUpResponse.fromJson(Map<String, dynamic> json) {
    return GiveUpResponse(
      status: (json['status'] ?? '').toString(),
      correctSentence: (json['correct_sentence'] ?? '').toString(),
    );
  }
}
class ListenSelectOption {
  final String text;
  final String? audioUrl;

  ListenSelectOption({
    required this.text,
    this.audioUrl,
  });

  factory ListenSelectOption.fromJson(Map<String, dynamic> json) {
    return ListenSelectOption(
      text: (json['text'] ?? '').toString(),
      audioUrl: json['audio_url']?.toString(),
    );
  }
}

class ListenSelectQuestion {
  final String questionId;
  final String cefrLevel;
  final String languageCode;
  final String prompt;
  final String? audioUrl;
  final List<ListenSelectOption> options;
  final int maxAttempts;
  final List<String> hints;

  ListenSelectQuestion({
    required this.questionId,
    required this.cefrLevel,
    required this.languageCode,
    required this.prompt,
    required this.audioUrl,
    required this.options,
    required this.maxAttempts,
    required this.hints,
  });

  factory ListenSelectQuestion.fromJson(Map<String, dynamic> json) {
    final opts = (json['options'] as List? ?? [])
        .map((e) => ListenSelectOption.fromJson(e as Map<String, dynamic>))
        .toList();

    return ListenSelectQuestion(
      questionId: json['question_id'] as String,
      cefrLevel: json['cefr_level'] as String,
      languageCode: json['language_code'] as String,
      prompt: (json['prompt'] ?? '').toString(),
      audioUrl: json['audio_url']?.toString(),
      options: opts,
      maxAttempts: (json['max_attempts'] as num).toInt(),
      hints: (json['hints'] as List).map((e) => e.toString()).toList(),
    );
  }
}

class ListenSelectResult {
  final bool isCorrect;
  final int pointsEarned;
  final int correctIndex;
  final ListenSelectOption? correctOption;
  final ListenSelectOption selectedOption;

  ListenSelectResult({
    required this.isCorrect,
    required this.pointsEarned,
    required this.correctIndex,
    required this.correctOption,
    required this.selectedOption,
  });

  factory ListenSelectResult.fromJson(Map<String, dynamic> json) {
    final correctOptJson = json['correct_option'];
    return ListenSelectResult(
      isCorrect: json['is_correct'] as bool,
      pointsEarned: (json['points_earned'] as num).toInt(),
      correctIndex: (json['correct_index'] as num).toInt(),
      correctOption: (correctOptJson is Map<String, dynamic>)
          ? ListenSelectOption.fromJson(correctOptJson)
          : null,
      selectedOption: ListenSelectOption.fromJson(
        json['selected_option'] as Map<String, dynamic>,
      ),
    );
  }
}

class ListenSelectGiveUpResponse {
  final String status;
  final int correctIndex;
  final ListenSelectOption? correctOption;

  ListenSelectGiveUpResponse({
    required this.status,
    required this.correctIndex,
    required this.correctOption,
  });

  factory ListenSelectGiveUpResponse.fromJson(Map<String, dynamic> json) {
    final correctOptJson = json['correct_option'];
    return ListenSelectGiveUpResponse(
      status: (json['status'] ?? '').toString(),
      correctIndex: (json['correct_index'] as num).toInt(),
      correctOption: (correctOptJson is Map<String, dynamic>)
          ? ListenSelectOption.fromJson(correctOptJson)
          : null,
    );
  }
}