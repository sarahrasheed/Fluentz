// challenge_player_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/daily_challenge_provider.dart';
import '../models/question.dart';
import '../l10n/dc_strings.dart';
import 'challenge_result_screen.dart';

class ChallengePlayerScreen extends StatefulWidget {
  const ChallengePlayerScreen({super.key});

  @override
  State<ChallengePlayerScreen> createState() => _ChallengePlayerScreenState();
}

class _ChallengePlayerScreenState extends State<ChallengePlayerScreen> {
  String? selectedOption;
  final TextEditingController _controller = TextEditingController();
  bool isChecking = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _resetInputOnly() {
    setState(() {
      isChecking = false;
      selectedOption = null;
      _controller.clear();
    });
  }
  Future<void> _openPlayer(BuildContext context) async {
    final provider = context.read<DailyChallengeProvider>();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: provider, // ✅ نفس الـ provider (ما بنعمل واحد جديد)
          child: const ChallengePlayerScreen(),
        ),
      ),
    );

    if (!mounted) return;

    // ✅ بعد الرجوع من اللاعب اعمل reload
    await provider.loadChallenge();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DailyChallengeProvider>();
    final s = DCStrings(p.uiLang);
    final isRtl = p.uiLang == "ar";

    final q = p.currentQuestion;

    if (q == null || p.challenge == null) {
      return Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(s.playerTitle)),
          body: const Center(child: Text("No question available")),
        ),
      );
    }

    final st = p.currentQuestionState;
    final attempts = st?.attempts ?? 0;
    final locked = st?.locked ?? false;
    final revealAnswer = st?.revealAnswer ?? false;
    final correctAnswer = st?.correctAnswer;
    final earnedPoints = st?.earnedPoints ?? 0;
    final isCorrect = st?.isCorrect;

    final total = p.challenge!.questions.length;
    final idx = p.currentIndex;

    // ✅ progress حسب عدد الأسئلة اللي خلصت (locked)
    final answered = p.answeredCount;
    final progress = total == 0 ? 0.0 : (answered / total).clamp(0.0, 1.0);

    // ✅ زر بعد lock:
    // - إذا كل الأسئلة Locked => Finish
    // - غير هيك => Next (حتى لو إنتِ بآخر index)
    final bool canFinish = locked && p.allLocked;

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.playerTitle),
          actions: [
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
              tooltip: s.exit,
            )
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _TopBar(
                  current: idx + 1,
                  total: total,
                  timeLeft: p.timeLeftText(),
                  progress: progress,
                ),
                const SizedBox(height: 12),

                _QuestionCard(
                  question: q,
                  selectedOption: selectedOption,
                  onSelectOption: locked
                      ? null
                      : (val) {
                    setState(() {
                      selectedOption = val;
                    });
                  },
                  controller: _controller,
                  enabledTyping: !locked,
                  s: s,
                ),

                const SizedBox(height: 12),

                _AttemptsInline(attempts: attempts, s: s),
                const SizedBox(height: 10),

                _FeedbackPill(
                  isCorrect: isCorrect,
                  reveal: revealAnswer,
                  correctAnswer: correctAnswer,
                  earnedPoints: earnedPoints,
                  s: s,
                ),
                const SizedBox(height: 12),

                // ✅ زر واحد فقط:
                // قبل lock: Check / Try again
                // بعد lock: Next أو Finish (حسب allLocked)
                if (!locked) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _canCheck(q, locked, st) ? () => _check(p, q) : null,
                      child: isChecking
                          ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                          : Text(attempts == 0 ? s.check : s.tryAgain),
                    ),
                  ),
                ] else ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _nextOrFinish(p, s),
                      child: Text(canFinish ? s.finish : s.next),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _canCheck(Question q, bool locked, QuestionState? st) {
    if (isChecking) return false;
    if (locked) return false;

    final answer = q.questionType == "fill_blank"
        ? _controller.text.trim()
        : (selectedOption ?? "");

    if (q.questionType == "fill_blank") {
      if (answer.isEmpty) return false;
    } else {
      if (selectedOption == null) return false;
    }

    // ✅ امنعي إعادة نفس الإجابة في محاولة ثانية
    if ((st?.attempts ?? 0) >= 1 && (st?.lastAnswer ?? "").isNotEmpty) {
      if (answer == st!.lastAnswer) return false;
    }

    return true;
  }

  Future<void> _check(DailyChallengeProvider p, Question q) async {
    setState(() => isChecking = true);

    final answer = q.questionType == "fill_blank"
        ? _controller.text.trim()
        : (selectedOption ?? "");

    try {
      final st = await p.answerCurrent(answer);
      setState(() => isChecking = false);

      // ✅ إذا كانت محاولة أولى وغلط ولسا السؤال مش locked
      if (st != null &&
          st.locked == false &&
          st.attempts == 1 &&
          st.isCorrect == false) {
        setState(() {
          selectedOption = null;
          _controller.clear();
        });
      }

      // ✅ إذا انقفل السؤال، سكّري الإدخال بصريًا
      if (st != null && st.locked) {
        FocusScope.of(context).unfocus();
      }
    } catch (e) {
      setState(() => isChecking = false);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll("Exception: ", ""))),
      );
    }
  }

  Future<void> _nextOrFinish(DailyChallengeProvider p, DCStrings s) async {
    // ✅ إذا كل الأسئلة Locked => submit
    if (p.allLocked) {
      try {
        final result = await p.submit();
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ChangeNotifierProvider.value(
              value: p, // ✅ نفس Provider
              child: ChallengeResultScreen(
                key: UniqueKey(),
              ),
            ),
            settings: RouteSettings(arguments: result), // ✅ نخلي result يوصل زي ما هو
          ),
        );

      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("${s.submitFailed} $e")),
        );
      }
      return;
    }

    // ✅ غير هيك: روح لأقرب سؤال مش Locked
    p.goToNextUnlocked();
    _resetInputOnly();
  }
}

class _AttemptsInline extends StatelessWidget {
  final int attempts;
  final DCStrings s;
  const _AttemptsInline({required this.attempts, required this.s});

  @override
  Widget build(BuildContext context) {
    if (attempts == 0) return const SizedBox.shrink();

    final left = (2 - attempts).clamp(0, 2);

    Widget dot(bool filled) => Container(
      width: 10,
      height: 10,
      margin: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? Theme.of(context).colorScheme.primary : Colors.black26,
      ),
    );

    return Row(
      children: [
        const Icon(Icons.repeat, size: 16, color: Colors.black54),
        const SizedBox(width: 8),
        Text(
          "${s.attempts}:",
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.black54,
          ),
        ),
        const SizedBox(width: 10),
        dot(left >= 2),
        dot(left >= 1),
        const SizedBox(width: 6),
        Text(
          "$left/2",
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Colors.black54,
          ),
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  final int current;
  final int total;
  final String timeLeft;
  final double progress;

  const _TopBar({
    required this.current,
    required this.total,
    required this.timeLeft,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Pill(text: "Q $current / $total", icon: Icons.quiz),
                const SizedBox(width: 8),
                _Pill(text: "⏳ $timeLeft", icon: Icons.timer),
                const Spacer(),
                const Icon(Icons.local_fire_department),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(value: progress, minHeight: 8),
            ),
          ],
        ),
      ),
    );
  }
}

// ✅ Highlight helper (بدل الأقواس)
Widget highlightWrongWordText(String text, String wrongWord) {
  // تنظيف الأقواس من النص والكلمة
  final cleanText = text.replaceAll("[", "").replaceAll("]", "");
  final cleanWrong = wrongWord.replaceAll("[", "").replaceAll("]", "");

  if (cleanWrong.isEmpty || !cleanText.contains(cleanWrong)) {
    return Text(
      cleanText,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    );
  }

  final parts = cleanText.split(cleanWrong);

  return RichText(
    text: TextSpan(
      style: const TextStyle(
        fontSize: 16,
        color: Colors.black87,
        fontWeight: FontWeight.w800,
      ),
      children: [
        TextSpan(text: parts[0]),
        TextSpan(
          text: cleanWrong,
          style: const TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.w900,
          ),
        ),
        TextSpan(text: parts.sublist(1).join(cleanWrong)),
      ],
    ),
  );
}


class _QuestionCard extends StatelessWidget {
  final Question question;
  final String? selectedOption;
  final ValueChanged<String?>? onSelectOption;
  final TextEditingController controller;
  final bool enabledTyping;
  final DCStrings s;

  const _QuestionCard({
    required this.question,
    required this.selectedOption,
    required this.onSelectOption,
    required this.controller,
    required this.enabledTyping,
    required this.s,
  });

  @override
  Widget build(BuildContext context) {
    final wrongWord = question.meta?["wrong_word"]?.toString() ?? "";

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            wrongWord.isNotEmpty
                ? highlightWrongWordText(question.prompt, wrongWord)
                : Text(
              question.prompt,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _buildBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (question.questionType) {
      case "mcq_sentence":
      case "mcq_word":
        final options = question.options;
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: options.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final opt = options[i];
            final selected = selectedOption == opt;

            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onSelectOption == null ? null : () => onSelectOption!(opt),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? Theme.of(context).colorScheme.primary
                        : Colors.black12,
                    width: selected ? 2 : 1,
                  ),
                  color: onSelectOption == null ? Colors.black.withOpacity(0.03) : null,
                ),
                child: Row(
                  children: [
                    Icon(
                      selected ? Icons.radio_button_checked : Icons.radio_button_off,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(opt, style: const TextStyle(fontSize: 15)),
                    ),
                  ],
                ),
              ),
            );
          },
        );

      case "fill_blank":
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.typeOneWord,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              enabled: enabledTyping,
              decoration: InputDecoration(
                hintText: s.yourAnswer,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                filled: true,
              ),
            ),
          ],
        );

      default:
        return const Center(child: Text("Unsupported question type"));
    }
  }
}

class _FeedbackPill extends StatelessWidget {
  final bool? isCorrect;
  final bool reveal;
  final String? correctAnswer;
  final int earnedPoints;
  final DCStrings s;

  const _FeedbackPill({
    required this.isCorrect,
    required this.reveal,
    required this.correctAnswer,
    required this.earnedPoints,
    required this.s,
  });

  @override
  Widget build(BuildContext context) {
    if (isCorrect == null && !reveal) return const SizedBox(height: 22);

    final ok = isCorrect == true;

    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: ok ? Colors.green.withOpacity(0.12) : Colors.red.withOpacity(0.12),
              border: Border.all(color: ok ? Colors.green : Colors.red),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(ok ? Icons.check_circle : Icons.cancel,
                        color: ok ? Colors.green : Colors.red),
                    const SizedBox(width: 8),
                    Text(
                      ok ? s.correctTxt : s.incorrectTxt,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: ok ? Colors.green : Colors.red,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      "+$earnedPoints",
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
                if (!ok && reveal && correctAnswer != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    "${s.correctAnswerLabel} $correctAnswer",
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final IconData icon;

  const _Pill({required this.text, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Colors.black.withOpacity(0.06),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
