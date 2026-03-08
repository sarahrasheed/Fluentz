class ScenarioChatTurn {
  final String role; // "user" | "assistant"
  final String content;

  ScenarioChatTurn({required this.role, required this.content});

  Map<String, dynamic> toJson() => {"role": role, "content": content};

  factory ScenarioChatTurn.fromJson(Map<String, dynamic> j) =>
      ScenarioChatTurn(role: j["role"], content: j["content"]);
}

class ScenarioErrorSpan {
  final int start;
  final int end;
  final String original;
  final String suggestion;
  final String type;
  final String explain;

  ScenarioErrorSpan({
    required this.start,
    required this.end,
    required this.original,
    required this.suggestion,
    required this.type,
    required this.explain,
  });

  factory ScenarioErrorSpan.fromJson(Map<String, dynamic> j) => ScenarioErrorSpan(
        start: j["start"],
        end: j["end"],
        original: j["original"] ?? "",
        suggestion: j["suggestion"] ?? "",
        type: j["type"] ?? "other",
        explain: j["explain"] ?? "",
      );
}

class ScenarioCorrection {
  final String corrected;
  final List<ScenarioErrorSpan> errors;

  ScenarioCorrection({required this.corrected, required this.errors});

  factory ScenarioCorrection.fromJson(Map<String, dynamic> j) => ScenarioCorrection(
        corrected: (j["corrected"] ?? "").toString(),
        errors: ((j["errors"] as List?) ?? [])
            .map((e) => ScenarioErrorSpan.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class ScenarioMessageResponse {
  final bool needsRetry;
  final String aiReply;
  final String ttsText;
  final ScenarioCorrection? correction;

  ScenarioMessageResponse({
    required this.needsRetry,
    required this.aiReply,
    required this.ttsText,
    required this.correction,
  });

  factory ScenarioMessageResponse.fromJson(Map<String, dynamic> j) => ScenarioMessageResponse(
        needsRetry: j["needs_retry"] == true,
        aiReply: (j["ai_reply"] ?? "").toString(),
        ttsText: (j["tts_text"] ?? j["ai_reply"] ?? "").toString(),
        correction: (j["correction"] == null)
            ? null
            : ScenarioCorrection.fromJson(Map<String, dynamic>.from(j["correction"])),
      );
}