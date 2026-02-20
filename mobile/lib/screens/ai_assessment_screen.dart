import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../theme/fluentz_colors.dart';
import '../widgets/auth_feedback.dart';
import '../widgets/assessment_progress.dart';
import '../widgets/assessment_option_tile.dart';

import 'MatchingResultsScreen.dart';
class AiAssessmentScreen extends StatefulWidget {
  const AiAssessmentScreen({
    super.key,
    required this.userId,
    required this.languageId,
    required this.languageName,
    this.onFinished,
  });

  final int userId;
  final int languageId;
  final String languageName;
  final VoidCallback? onFinished;

  @override
  State<AiAssessmentScreen> createState() => _AiAssessmentScreenState();
}

class _AiAssessmentScreenState extends State<AiAssessmentScreen> {
  static const int _backendPort = 8000;

  bool _loading = false;

  String? _stateToken;
  String? _answerKey;

  bool _done = false;
  int _step = 1;
  int _total = 15;
  int _score = 0;

  String _type = "mcq";
  String _skill = "vocab";
  String _targetCefr = "A1";
  String _prompt = "";
  List<String> _options = const [];
  int? _selectedIndex;

  bool _revealed = false;
  int? _correctIndex;
  bool _lastWasCorrect = false;

  Map<String, dynamic>? _pendingNextPayload;

  String _finalCefr = "";
  String _savedLevel = "";

  List<String> _strengths = const [];
  List<String> _weaknesses = const [];

  String _baseUrl() {
    if (kIsWeb) return "http://127.0.0.1:$_backendPort";
    return "http://10.0.2.2:$_backendPort";
  }

  String _extractDetail(String body,
      {String fallback = "Something went wrong"}) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded["detail"] != null) {
        final detail = decoded["detail"];
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first["msg"] != null) {
            return first["msg"].toString();
          }
        }
        return detail.toString();
      }
      if (decoded is Map && decoded["message"] != null) {
        return decoded["message"].toString();
      }
    } catch (_) {}
    return fallback;
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _loading = true);
    try {
      final url = Uri.parse("${_baseUrl()}/assessment/ai/start");
      final res = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "user_id": widget.userId,
          "language_id": widget.languageId,
        }),
      );

      if (!mounted) return;

      if (res.statusCode != 200) {
        setState(() => _loading = false);
        showAuthError(
          context,
          _extractDetail(res.body, fallback: "Failed to start assessment"),
        );
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      _applyQuestionPayload(data);

      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAuthError(
          context, "Cannot reach server. Make sure backend is running.");
    }
  }

  void _applyQuestionPayload(Map<String, dynamic> data) {
    _done = (data["done"] == true);

    _stateToken = (data["state_token"] ?? "").toString();
    _answerKey = (data["answer_key"] ?? "").toString();

    _step = (data["step"] is int)
        ? data["step"] as int
        : int.tryParse("${data["step"]}") ?? 1;
    _total = (data["total"] is int)
        ? data["total"] as int
        : int.tryParse("${data["total"]}") ?? _total;

    _type = (data["type"] ?? "mcq").toString();
    _skill = (data["skill"] ?? "vocab").toString();
    _targetCefr = (data["target_cefr"] ?? "A1").toString();
    _prompt = (data["prompt"] ?? "").toString();

    final opts = data["options"];
    _options =
    (opts is List) ? opts.map((e) => e.toString()).toList() : const [];

    _selectedIndex = null;

    _finalCefr = (data["final_cefr"] ?? "").toString();
    _savedLevel = (data["saved_level"] ?? "").toString();

    _score = (data["score"] is int)
        ? data["score"] as int
        : int.tryParse("${data["score"]}") ?? _score;

    final s = data["strengths"];
    _strengths = (s is List) ? s.map((e) => e.toString()).toList() : const [];

    final w = data["weaknesses"];
    _weaknesses = (w is List) ? w.map((e) => e.toString()).toList() : const [];

    _revealed = false;
    _correctIndex = null;
    _lastWasCorrect = false;
    _pendingNextPayload = null;
  }

  Future<void> _checkAnswer() async {
    if (_done) return;

    if ((_stateToken ?? "").isEmpty || (_answerKey ?? "").isEmpty) {
      showAuthError(context, "Assessment state is missing. Please restart.");
      return;
    }
    if (_selectedIndex == null) {
      showAuthError(context, "Please select an answer.");
      return;
    }

    setState(() => _loading = true);

    try {
      final url = Uri.parse("${_baseUrl()}/assessment/ai/answer");
      final res = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "state_token": _stateToken,
          "answer_key": _answerKey,
          "choice_index": _selectedIndex,
        }),
      );

      if (!mounted) return;

      if (res.statusCode != 200) {
        setState(() => _loading = false);
        showAuthError(
          context,
          _extractDetail(res.body, fallback: "Failed to submit answer"),
        );
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;

      // ✅ finished -> show result screen (no navigation yet)
      if (data["done"] == true) {
        setState(() {
          _loading = false;
          _applyQuestionPayload(data);
        });
        return;
      }

      // prev_result
      bool isCorrect = false;
      int? correctIdx;

      final prev = data["prev_result"];
      if (prev is Map) {
        isCorrect = prev["is_correct"] == true;
        final ci = prev["correct_index"];
        if (ci is int) correctIdx = ci;
      }

      setState(() {
        _loading = false;
        _revealed = true;
        _lastWasCorrect = isCorrect;
        _correctIndex = correctIdx;
        _pendingNextPayload = data;
      });

      // ✅ correct -> auto move on
      if (isCorrect) {
        await Future.delayed(const Duration(milliseconds: 650));
        if (!mounted) return;

        final next = _pendingNextPayload;
        if (next != null) {
          setState(() => _applyQuestionPayload(next));
        }
      }
      // ❌ wrong -> wait for Continue
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAuthError(context, "Server error. Please try again.");
    }
  }

  void _continueNext() {
    final next = _pendingNextPayload;
    if (next == null) return;

    setState(() {
      _applyQuestionPayload(next);
    });
  }

  String _prettySkill(String s) {
    switch (s) {
      case "vocab":
        return "Vocabulary";
      case "grammar":
        return "Grammar";
      case "meaning":
        return "Word Meaning";
      case "reading":
        return "Reading";
      default:
        return s;
    }
  }

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: FluentzColors.navy.withOpacity(0.85),
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
    );
  }

  void _goToMatchingResults() {
    // optional callback for parent navigation
    if (widget.onFinished != null) {
      widget.onFinished!();
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MatchingResultsScreen(
          userId: widget.userId.toString(), userName: '', // ✅ adjust if your constructor differs
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = FluentzColors.navy;

    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      appBar: AppBar(
        backgroundColor: FluentzColors.lightYellow,
        elevation: 0,
        foregroundColor: FluentzColors.navy,
        title: Text(
          "Assessment • ${widget.languageName}",
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: _done ? _buildResult() : _buildQuestion(borderColor),
          ),
          if (_loading)
            Container(
              color: Colors.black.withOpacity(0.06),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _promptWidget() {
    if (_type != "fill_blank" || !_prompt.contains("____")) {
      return Text(
        _prompt,
        style: const TextStyle(
          fontSize: 16,
          height: 1.35,
          color: FluentzColors.navy,
          fontWeight: FontWeight.w800,
        ),
      );
    }

    final parts = _prompt.split("____");
    final spans = <TextSpan>[];
    for (var i = 0; i < parts.length; i++) {
      spans.add(TextSpan(text: parts[i]));
      if (i != parts.length - 1) {
        spans.add(
          TextSpan(
            text: " ____ ",
            style: TextStyle(
              backgroundColor: FluentzColors.hotYellow.withOpacity(0.35),
              fontWeight: FontWeight.w900,
            ),
          ),
        );
      }
    }

    return RichText(
      text: TextSpan(
        style: const TextStyle(
          fontSize: 16,
          height: 1.35,
          color: FluentzColors.navy,
          fontWeight: FontWeight.w800,
        ),
        children: spans,
      ),
    );
  }

  Widget _buildQuestion(Color borderColor) {
    final questionKey = "${_step}_${_type}_${_prompt}";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Image.asset(
                "assets/images/fluentz_logo.png",
                height: 28,
                fit: BoxFit.contain,
              ),
            ),
            Expanded(
              child: AssessmentProgress(current: _step, total: _total),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Container(
            key: ValueKey(questionKey),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
              boxShadow: [
                BoxShadow(
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                  color: Colors.black.withOpacity(0.04),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Question $_step",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: FluentzColors.navy.withOpacity(0.55),
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                _promptWidget(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: ListView.separated(
            itemCount: _options.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final selected = _selectedIndex == i;
              final isCorrectOption = (_correctIndex == i);

              Color tileBorder = borderColor;
              Color? fill;

              if (_revealed) {
                if (isCorrectOption) {
                  tileBorder = Colors.green;
                  fill = Colors.green.withOpacity(0.10);
                }
                if (selected && !isCorrectOption) {
                  tileBorder = Colors.red;
                  fill = Colors.red.withOpacity(0.10);
                }
              }

              return AssessmentOptionTile(
                text: _options[i],
                selected: selected,
                borderColor: tileBorder,
                fillColor: fill, // ✅ widget must support this param
                onTap: (_revealed || _loading)
                    ? null
                    : () => setState(() => _selectedIndex = i),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: _loading
                ? null
                : (_revealed
                ? (_lastWasCorrect ? null : _continueNext)
                : (_selectedIndex == null ? null : _checkAnswer)),
            style: ElevatedButton.styleFrom(
              backgroundColor: FluentzColors.navy,
              foregroundColor: Colors.white,
              disabledBackgroundColor: FluentzColors.navy.withOpacity(0.35),
              disabledForegroundColor: Colors.white.withOpacity(0.9),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              _revealed ? (_lastWasCorrect ? "..." : "Continue") : "Check",
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResult() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Assessment results",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: FluentzColors.navy,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Level: ${_finalCefr.isEmpty ? "-" : _finalCefr}",
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: FluentzColors.navy,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Score: $_score / $_total",
                style: TextStyle(
                  color: FluentzColors.navy.withOpacity(0.75),
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (_savedLevel.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  "Saved level: $_savedLevel",
                  style: TextStyle(
                    color: FluentzColors.navy.withOpacity(0.65),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (_strengths.isNotEmpty) ...[
                Text(
                  "Strengths",
                  style: TextStyle(
                    color: FluentzColors.navy.withOpacity(0.75),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                  _strengths.map((s) => _chip(_prettySkill(s))).toList(),
                ),
                const SizedBox(height: 12),
              ],
              if (_weaknesses.isNotEmpty) ...[
                Text(
                  "Needs practice",
                  style: TextStyle(
                    color: FluentzColors.navy.withOpacity(0.75),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                  _weaknesses.map((w) => _chip(_prettySkill(w))).toList(),
                ),
              ],
            ],
          ),
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: _goToMatchingResults,
            style: ElevatedButton.styleFrom(
              backgroundColor: FluentzColors.navy,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Text(
              "Continue",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }
}