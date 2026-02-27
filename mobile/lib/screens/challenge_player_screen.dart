// challenge_player_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/daily_challenge_provider.dart';
import '../models/question.dart';
import '../l10n/dc_strings.dart';
import 'challenge_result_screen.dart';

// ✅ عدّل المسار حسب مكان ملف الألوان عندك
import '../theme/fluentz_colors.dart';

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
          backgroundColor: FluentzColors.bgMain,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: Text(
              s.playerTitle,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: FluentzColors.textPrimary,
              ),
            ),
          ),
          body: const Center(
            child: Text(
              "No question available",
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: FluentzColors.textSecondary,
              ),
            ),
          ),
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
        backgroundColor: FluentzColors.bgMain,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            s.playerTitle,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: FluentzColors.textPrimary,
            ),
          ),
          actions: [
            _iconPillButton(
              tooltip: s.exit,
              icon: Icons.close,
              onTap: () => Navigator.pop(context),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
                  locked: locked,
                  isCorrect: isCorrect,
                  reveal: revealAnswer,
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
                    height: 52,
                    child: _gradientButton(
                      enabled: _canCheck(q, locked, st),
                      text: isChecking
                          ? s.check
                          : (attempts == 0 ? s.check : s.tryAgain),
                      busy: isChecking,
                      onTap: _canCheck(q, locked, st) ? () => _check(p, q) : null,
                    ),
                  ),
                ] else ...[
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: _gradientButton(
                      enabled: true,
                      text: canFinish ? s.finish : s.next,
                      onTap: () => _nextOrFinish(p, s),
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

  // -------------------------
  // Premium UI helpers
  // -------------------------
  Widget _iconPillButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: FluentzColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: FluentzColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 14,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(icon, color: FluentzColors.navy, size: 20),
        ),
      ),
    );
  }

  Widget _gradientButton({
    required bool enabled,
    required String text,
    required VoidCallback? onTap,
    bool busy = false,
  }) {
    final grad = LinearGradient(
      colors: enabled
          ? [FluentzColors.accent, FluentzColors.navy]
          : [FluentzColors.surfaceAlt, FluentzColors.surfaceAlt],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    );

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          gradient: grad,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: FluentzColors.border),
          boxShadow: enabled
              ? [
            BoxShadow(
              color: FluentzColors.accent.withOpacity(0.22),
              blurRadius: 22,
              offset: const Offset(0, 12),
            )
          ]
              : [],
        ),
        child: Center(
          child: busy
              ? const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          )
              : Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: enabled ? Colors.white : FluentzColors.textSecondary,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------
  // Logic
  // -------------------------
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
            settings: RouteSettings(arguments: result),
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

// -------------------------
// Attempts row (Premium)
// -------------------------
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
        color: filled
            ? FluentzColors.accent
            : FluentzColors.textSecondary.withOpacity(0.25),
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: FluentzColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FluentzColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: FluentzColors.purple.withOpacity(0.18),
            ),
            child: const Icon(Icons.repeat, size: 18, color: FluentzColors.navy),
          ),
          const SizedBox(width: 10),
          Text(
            "${s.attempts}:",
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: FluentzColors.textPrimary,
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
              fontWeight: FontWeight.w900,
              color: FluentzColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------
// Top bar (Premium)
// -------------------------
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
    return Container(
      decoration: BoxDecoration(
        color: FluentzColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: FluentzColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Pill(
                  text: "Q $current / $total",
                  icon: Icons.quiz_outlined,
                  bg: FluentzColors.lightBlue.withOpacity(0.22),
                ),
                const SizedBox(width: 8),
                _Pill(
                  text: "⏳ $timeLeft",
                  icon: Icons.timer_outlined,
                  bg: FluentzColors.hotYellow.withOpacity(0.22),
                ),
                const Spacer(),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      colors: [
                        FluentzColors.accent.withOpacity(0.95),
                        FluentzColors.navy.withOpacity(0.95),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Icon(Icons.local_fire_department,
                      color: Colors.white, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 9,
                backgroundColor: FluentzColors.surfaceAlt,
                valueColor: const AlwaysStoppedAnimation<Color>(FluentzColors.accent),
              ),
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
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w900,
        color: FluentzColors.textPrimary,
      ),
    );
  }

  final parts = cleanText.split(cleanWrong);

  return RichText(
    text: TextSpan(
      style: const TextStyle(
        fontSize: 16,
        color: FluentzColors.textPrimary,
        fontWeight: FontWeight.w900,
      ),
      children: [
        TextSpan(text: parts[0]),
        TextSpan(
          text: cleanWrong,
          style: const TextStyle(
            color: FluentzColors.error,
            fontWeight: FontWeight.w900,
          ),
        ),
        TextSpan(text: parts.sublist(1).join(cleanWrong)),
      ],
    ),
  );
}

// -------------------------
// Question card (Premium)
// -------------------------
class _QuestionCard extends StatelessWidget {
  final Question question;
  final String? selectedOption;
  final ValueChanged<String?>? onSelectOption;
  final TextEditingController controller;
  final bool enabledTyping;
  final DCStrings s;

  final bool locked;
  final bool? isCorrect;
  final bool reveal;

  const _QuestionCard({
    required this.question,
    required this.selectedOption,
    required this.onSelectOption,
    required this.controller,
    required this.enabledTyping,
    required this.s,
    required this.locked,
    required this.isCorrect,
    required this.reveal,
  });

  @override
  Widget build(BuildContext context) {
    final wrongWord = question.meta?["wrong_word"]?.toString() ?? "";

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            FluentzColors.surface,
            FluentzColors.surfaceAlt.withOpacity(0.7),
          ],
        ),
        border: Border.all(color: FluentzColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // tiny status hint
            _statusMiniBar(),
            const SizedBox(height: 12),

            wrongWord.isNotEmpty
                ? highlightWrongWordText(question.prompt, wrongWord)
                : Text(
              question.prompt,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: FluentzColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            _buildBody(context),
          ],
        ),
      ),
    );
  }

  Widget _statusMiniBar() {
    Color c = FluentzColors.textSecondary.withOpacity(0.4);
    String t = "";

    if (locked) {
      if (isCorrect == true) {
        c = FluentzColors.success;
        t = "Correct";
      } else {
        c = FluentzColors.error;
        t = reveal ? "Revealed" : "Locked";
      }
    } else {
      c = FluentzColors.accent;
      t = "In progress";
    }

    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          t,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: FluentzColors.textSecondary,
          ),
        ),
      ],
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
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final opt = options[i];
            final selected = selectedOption == opt;
            final disabled = onSelectOption == null;

            return InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: disabled ? null : () => onSelectOption!(opt),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected
                        ? FluentzColors.accent
                        : FluentzColors.border,
                    width: selected ? 2 : 1,
                  ),
                  color: selected
                      ? FluentzColors.accent.withOpacity(0.08)
                      : (disabled
                      ? FluentzColors.surfaceAlt.withOpacity(0.65)
                      : FluentzColors.surface),
                  boxShadow: selected
                      ? [
                    BoxShadow(
                      color: FluentzColors.accent.withOpacity(0.16),
                      blurRadius: 16,
                      offset: const Offset(0, 10),
                    ),
                  ]
                      : [],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? FluentzColors.accent
                            : FluentzColors.surfaceAlt,
                        border: Border.all(color: FluentzColors.border),
                      ),
                      child: Icon(
                        selected ? Icons.check : Icons.circle,
                        size: 14,
                        color:
                        selected ? Colors.white : FluentzColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        opt,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: disabled
                              ? FluentzColors.textSecondary
                              : FluentzColors.textPrimary,
                        ),
                      ),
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
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: FluentzColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              enabled: enabledTyping,
              decoration: InputDecoration(
                hintText: s.yourAnswer,
                hintStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: FluentzColors.textSecondary,
                ),
                filled: true,
                fillColor: enabledTyping
                    ? FluentzColors.surface
                    : FluentzColors.surfaceAlt.withOpacity(0.7),
                contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: FluentzColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: FluentzColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide:
                  const BorderSide(color: FluentzColors.accent, width: 2),
                ),
              ),
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: FluentzColors.textPrimary,
              ),
            ),
          ],
        );

      default:
        return const Center(child: Text("Unsupported question type"));
    }
  }
}

// -------------------------
// Feedback (Premium)
// -------------------------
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
    final bg = ok
        ? FluentzColors.success.withOpacity(0.12)
        : FluentzColors.error.withOpacity(0.12);
    final br = ok ? FluentzColors.success : FluentzColors.error;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: FluentzColors.surface,
        border: Border.all(color: FluentzColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: bg,
          border: Border.all(color: br),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(ok ? Icons.check_circle : Icons.cancel, color: br),
                const SizedBox(width: 8),
                Text(
                  ok ? s.correctTxt : s.incorrectTxt,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: br,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: FluentzColors.surface,
                    border: Border.all(color: FluentzColors.border),
                  ),
                  child: Text(
                    "+$earnedPoints",
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (!ok && reveal && correctAnswer != null) ...[
              const SizedBox(height: 8),
              Text(
                "${s.correctAnswerLabel} $correctAnswer",
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: FluentzColors.textPrimary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// -------------------------
// Pill (Premium)
// -------------------------
class _Pill extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? bg;

  const _Pill({required this.text, required this.icon, this.bg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: bg ?? FluentzColors.surfaceAlt,
        border: Border.all(color: FluentzColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: FluentzColors.navy),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: FluentzColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}