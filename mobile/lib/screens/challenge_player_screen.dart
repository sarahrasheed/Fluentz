import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/daily_challenge_provider.dart';
import '../models/question.dart';
import '../l10n/dc_strings.dart';
import 'challenge_result_screen.dart';
import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';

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
          backgroundColor: FluentzColors.lightYellow,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            title: Text(
              s.playerTitle,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: FluentzColors.navy,
              ),
            ),
          ),
          body: Stack(
            children: [
              const BackgroundBlobs(),
              const SafeArea(
                child: Center(
                  child: Text(
                    "No question available",
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: FluentzColors.navy,
                    ),
                  ),
                ),
              ),
            ],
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
    final answered = p.answeredCount;
    final progress = total == 0 ? 0.0 : (answered / total).clamp(0.0, 1.0);

    final bool canFinish = locked && p.allLocked;

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: FluentzColors.lightYellow,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          title: Text(
            s.playerTitle,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: FluentzColors.navy,
            ),
          ),
          actions: [
            _iconPillButton(
              tooltip: s.exit,
              icon: Icons.close_rounded,
              onTap: () => Navigator.pop(context),
            ),
            const SizedBox(width: 10),
          ],
        ),
        body: Stack(
          children: [
            const BackgroundBlobs(),
            SafeArea(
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
                    const SizedBox(height: 14),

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
                          onTap: _canCheck(q, locked, st)
                              ? () => _check(p, q)
                              : null,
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
          ],
        ),
      ),
    );
  }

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
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.95),
            shape: BoxShape.circle,
            border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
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
          ? [FluentzColors.navy, FluentzColors.lightBlue]
          : [
              FluentzColors.lightYellow.withOpacity(0.85),
              FluentzColors.lightYellow.withOpacity(0.85),
            ],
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
          border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: FluentzColors.navy.withOpacity(0.18),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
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
                    color: enabled
                        ? Colors.white
                        : FluentzColors.navy.withOpacity(0.45),
                    fontSize: 14,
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

      if (st != null &&
          st.locked == false &&
          st.attempts == 1 &&
          st.isCorrect == false) {
        setState(() {
          selectedOption = null;
          _controller.clear();
        });
      }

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
    if (p.allLocked) {
      try {
        final result = await p.submit();
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ChangeNotifierProvider.value(
              value: p,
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
            color: filled
                ? FluentzColors.navy
                : FluentzColors.navy.withOpacity(0.20),
          ),
        );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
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
              color: FluentzColors.purple.withOpacity(0.15),
            ),
            child: const Icon(
              Icons.repeat,
              size: 18,
              color: FluentzColors.navy,
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            "Attempts:",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: FluentzColors.navy,
            ),
          ),
          const SizedBox(width: 10),
          dot(left >= 2),
          dot(left >= 1),
          const SizedBox(width: 6),
          Text(
            "$left/2",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: FluentzColors.navy.withOpacity(0.70),
            ),
          ),
        ],
      ),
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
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
                  bg: FluentzColors.lightBlue.withOpacity(0.18),
                ),
                const SizedBox(width: 8),
                _Pill(
                  text: timeLeft,
                  icon: Icons.timer_outlined,
                  bg: FluentzColors.hotYellow.withOpacity(0.22),
                ),
                const Spacer(),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      colors: [
                        FluentzColors.navy,
                        FluentzColors.lightBlue,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Icon(
                    Icons.local_fire_department_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 9,
                backgroundColor: FluentzColors.lightYellow.withOpacity(0.55),
                valueColor:
                    const AlwaysStoppedAnimation<Color>(FluentzColors.navy),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget highlightWrongWordText(String text, String wrongWord) {
  final cleanText = text.replaceAll("[", "").replaceAll("]", "");
  final cleanWrong = wrongWord.replaceAll("[", "").replaceAll("]", "");

  if (cleanWrong.isEmpty || !cleanText.contains(cleanWrong)) {
    return const SizedBox.shrink();
  }

  final startIndex = cleanText.indexOf(cleanWrong);
  final endIndex = startIndex + cleanWrong.length;

  return RichText(
    text: TextSpan(
      style: const TextStyle(
        fontSize: 16,
        color: FluentzColors.navy,
        fontWeight: FontWeight.w900,
        height: 1.4,
      ),
      children: [
        TextSpan(text: cleanText.substring(0, startIndex)),
        TextSpan(
          text: cleanWrong,
          style: const TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.w900,
          ),
        ),
        TextSpan(text: cleanText.substring(endIndex)),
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
            Colors.white.withOpacity(0.96),
            FluentzColors.lightYellow.withOpacity(0.55),
          ],
        ),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _statusMiniBar(),
            const SizedBox(height: 12),
            wrongWord.isNotEmpty
                ? highlightWrongWordText(question.prompt, wrongWord)
                : Text(
                    question.prompt,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.navy,
                      height: 1.4,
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
    Color c = FluentzColors.navy.withOpacity(0.35);
    String t = "";

    if (locked) {
      if (isCorrect == true) {
        c = Colors.green;
        t = "Correct";
      } else {
        c = Colors.red;
        t = reveal ? "Revealed" : "Locked";
      }
    } else {
      c = FluentzColors.lightBlue;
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
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: FluentzColors.navy.withOpacity(0.70),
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
                        ? FluentzColors.navy
                        : FluentzColors.navy.withOpacity(0.08),
                    width: selected ? 2 : 1,
                  ),
                  color: selected
                      ? FluentzColors.lightBlue.withOpacity(0.10)
                      : (disabled
                          ? FluentzColors.lightYellow.withOpacity(0.35)
                          : Colors.white),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: FluentzColors.navy.withOpacity(0.10),
                            blurRadius: 14,
                            offset: const Offset(0, 8),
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
                            ? FluentzColors.navy
                            : FluentzColors.lightYellow.withOpacity(0.70),
                        border: Border.all(
                          color: FluentzColors.navy.withOpacity(0.10),
                        ),
                      ),
                      child: Icon(
                        selected
                            ? Icons.check_rounded
                            : Icons.circle_outlined,
                        size: 14,
                        color: selected
                            ? Colors.white
                            : FluentzColors.navy.withOpacity(0.45),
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
                              ? FluentzColors.navy.withOpacity(0.55)
                              : FluentzColors.navy,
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
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: FluentzColors.navy.withOpacity(0.65),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              enabled: enabledTyping,
              decoration: InputDecoration(
                hintText: s.yourAnswer,
                hintStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: FluentzColors.navy.withOpacity(0.45),
                ),
                filled: true,
                fillColor: enabledTyping
                    ? Colors.white
                    : FluentzColors.lightYellow.withOpacity(0.45),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: FluentzColors.navy.withOpacity(0.08),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: FluentzColors.navy.withOpacity(0.08),
                  ),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(18)),
                  borderSide:
                      BorderSide(color: FluentzColors.lightBlue, width: 2),
                ),
              ),
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: FluentzColors.navy,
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
    final bg = ok
        ? Colors.green.withOpacity(0.10)
        : Colors.red.withOpacity(0.10);
    final br = ok ? Colors.green : Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withOpacity(0.94),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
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
                Icon(
                  ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: br,
                ),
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
                    color: Colors.white.withOpacity(0.92),
                    border: Border.all(
                      color: FluentzColors.navy.withOpacity(0.08),
                    ),
                  ),
                  child: Text(
                    "+$earnedPoints",
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.navy,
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
                  color: FluentzColors.navy,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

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
        color: bg ?? FluentzColors.lightYellow.withOpacity(0.45),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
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
              color: FluentzColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}