import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import '../../widgets/background_blobs.dart';
import '../../widgets/attempts_indicator.dart';
import 'build_sentence_controller.dart';
import 'sentence_builder.dart';
import 'word_bank.dart';

class BuildSentencePlayScreen extends StatefulWidget {
  final String userId;

  const BuildSentencePlayScreen({
    super.key,
    required this.userId,
  });

  @override
  State<BuildSentencePlayScreen> createState() => _BuildSentencePlayScreenState();
}

class _BuildSentencePlayScreenState extends State<BuildSentencePlayScreen> {
  late final BuildSentenceController controller;

  bool _revealAnswer = false;
  bool _revealScheduled = false;
  String? _lastQuestionId;

  bool _hintUsedThisQuestion = false;
  bool _hintLoading = false;

  static const int _roundSize = 5;
  int _roundIndex = 0;
  int _roundPoints = 0;
  int _roundAttempts = 0;
  int _roundCorrect = 0;
  int _roundGiveUps = 0;

  final List<String> _roundSeenIds = [];

  @override
  void initState() {
    super.initState();
    controller = BuildSentenceController();
    _roundSeenIds.clear();
    controller.loadNextQuestion(userId: widget.userId);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<bool?> _showRoundSummaryDialog() {
    String title;
    String emoji;

    if (_roundCorrect == 5) {
      title = 'Excellent performance!';
      emoji = '🏆';
    } else if (_roundCorrect == 4) {
      title = 'Great job!';
      emoji = '🌟';
    } else if (_roundCorrect == 3) {
      title = 'Good effort!';
      emoji = '👍';
    } else if (_roundCorrect == 2) {
      title = 'Keep going!';
      emoji = '💪';
    } else {
      title = 'Nice start!';
      emoji = '🌱';
    }

    final summaryLines = [
      'Correct: $_roundCorrect/$_roundSize',
      'Attempts: $_roundAttempts',
      'Points: $_roundPoints',
      if (_roundGiveUps > 0) 'Give up: $_roundGiveUps',
    ];

    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            '$emoji Round complete',
            style: const TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: FluentzColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              ...summaryLines.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    '• $t',
                    style: const TextStyle(
                      color: FluentzColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text(
                'Back to games',
                style: TextStyle(
                  color: FluentzColors.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: FluentzColors.navy,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Play another round',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _useRevealFirstHint() async {
    if (!controller.hasQuestion) return;
    if (_hintUsedThisQuestion || _hintLoading) return;

    setState(() => _hintLoading = true);

    try {
      await controller.useHint(userId: widget.userId, hintType: 'reveal_first');
      if (!mounted) return;

      setState(() {
        _hintUsedThisQuestion = true;
        _hintLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _hintLoading = false);
    }
  }

  Widget _statusLine({required bool isQuestionFinished}) {
    final res = controller.lastResult;

    if (res == null && controller.errorMessage == null) {
      return const SizedBox.shrink();
    }

    if (controller.errorMessage != null) {
      return _InlineStatus(
        icon: Icons.error_outline_rounded,
        text: controller.errorMessage!,
        tone: _StatusTone.danger,
      );
    }

    if (res == null) return const SizedBox.shrink();

    if (res.isCorrect) {
      return _InlineStatus(
        icon: Icons.check_circle_outline_rounded,
        text: 'Correct (+${res.pointsEarned})',
        tone: _StatusTone.success,
      );
    }

    if (controller.gaveUpThisQuestion) {
      return const SizedBox.shrink();
    }

    final showWrong = controller.hasAttemptsLeft || !_revealAnswer;
    if (!showWrong) return const SizedBox.shrink();

    return const _InlineStatus(
      icon: Icons.cancel_outlined,
      text: 'Wrong',
      tone: _StatusTone.danger,
    );
  }

  Widget _answerRevealCard({
    required bool show,
    required String correctSentence,
  }) {
    if (!show) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.93),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: FluentzColors.lightBlue.withOpacity(0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.lightbulb_outline_rounded,
              color: FluentzColors.lightBlue,
              size: 20,
            ),
          ),
          title: const Text(
            'Show correct answer',
            style: TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
            ),
          ),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: FluentzColors.lightYellow.withOpacity(0.45),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
              ),
              child: Text(
                correctSentence,
                style: const TextStyle(
                  color: FluentzColors.navy,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final isSolved = controller.lastResult?.isCorrect == true;
        final isWrong =
            controller.lastResult != null && controller.lastResult!.isCorrect == false;

        final isQuestionFinished = isSolved || !controller.hasAttemptsLeft;
        final isLastQuestionInRound = (_roundIndex == _roundSize - 1);

        final qid = controller.question?.questionId;
        if (qid != null && qid != _lastQuestionId) {
          _lastQuestionId = qid;
          _revealAnswer = false;
          _revealScheduled = false;
          _hintUsedThisQuestion = false;
          _hintLoading = false;
        }

        final isOutOfAttemptsWrong = isWrong && !controller.hasAttemptsLeft;
        final showAnswerNow = controller.gaveUpThisQuestion || _revealAnswer;

        if (isOutOfAttemptsWrong && !controller.gaveUpThisQuestion) {
          _scheduleRevealAnswerIfNeeded();
        }

        return Scaffold(
          backgroundColor: FluentzColors.lightYellow,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            foregroundColor: FluentzColors.navy,
            title: const Text(
              'Build Sentence',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: (controller.loading ||
                          controller.submitting ||
                          _hintUsedThisQuestion ||
                          _hintLoading ||
                          !controller.hasQuestion ||
                          isQuestionFinished)
                      ? null
                      : () async => await _useRevealFirstHint(),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.90),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: FluentzColors.navy.withOpacity(0.08),
                      ),
                    ),
                    child: Center(
                      child: _hintLoading
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              _hintUsedThisQuestion
                                  ? Icons.lightbulb
                                  : Icons.lightbulb_outline_rounded,
                              color: FluentzColors.navy,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: Stack(
            children: [
              const BackgroundBlobs(),
              controller.loading
                  ? const Center(child: CircularProgressIndicator())
                  : (!controller.hasQuestion)
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              controller.errorMessage ?? 'No question loaded.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: FluentzColors.navy,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        )
                      : SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                            child: Column(
                              children: [
                                _TopGameBar(
                                  roundText: '${_roundIndex + 1}/$_roundSize',
                                  attemptNo: controller.attemptNo,
                                  maxAttempts: controller.maxAttempts,
                                ),
                                const SizedBox(height: 12),
                                _PromptCard(
                                  prompt: controller.question!.prompt,
                                ),
                                const SizedBox(height: 10),
                                _statusLine(isQuestionFinished: isQuestionFinished),
                                const SizedBox(height: 10),
                                if ((isOutOfAttemptsWrong && showAnswerNow) ||
                                    controller.gaveUpThisQuestion)
                                  _answerRevealCard(
                                    show: true,
                                    correctSentence:
                                        controller.lastResult?.correctSentence ?? '',
                                  ),
                                if ((isOutOfAttemptsWrong && showAnswerNow) ||
                                    controller.gaveUpThisQuestion)
                                  const SizedBox(height: 10),
                                _SectionLabel(
                                  icon: Icons.edit_rounded,
                                  title: 'Your sentence',
                                ),
                                const SizedBox(height: 8),
                                SentenceBuilder(
                                  tokens: controller.selectedTokens,
                                  onRemove: controller.unselectToken,
                                  onClear: controller.clearSelection,
                                ),
                                const SizedBox(height: 12),
                                _SectionLabel(
                                  icon: Icons.view_module_rounded,
                                  title: 'Word bank',
                                ),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.90),
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color: FluentzColors.navy.withOpacity(0.08),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.05),
                                          blurRadius: 16,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: SingleChildScrollView(
                                      child: WordBank(
                                        tokens: controller.wordBank,
                                        onSelect: controller.selectToken,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (!isQuestionFinished) ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SizedBox(
                                          height: 52,
                                          child: _PrimaryActionButton(
                                            text: 'Submit',
                                            icon: Icons.check_rounded,
                                            enabled: !(controller.submitting ||
                                                controller.selectedTokens.isEmpty),
                                            loading: controller.submitting,
                                            onTap: () async {
                                              await controller.submit(
                                                  userId: widget.userId);
                                            },
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        height: 52,
                                        child: _SecondaryActionButton(
                                          text: 'Give up',
                                          onTap: controller.submitting
                                              ? null
                                              : () async {
                                                  await controller.giveUp(
                                                      userId: widget.userId);
                                                },
                                        ),
                                      ),
                                    ],
                                  ),
                                ] else ...[
                                  SizedBox(
                                    width: double.infinity,
                                    height: 52,
                                    child: _PrimaryActionButton(
                                      text: isLastQuestionInRound
                                          ? 'Finish round'
                                          : 'Next question',
                                      icon: isLastQuestionInRound
                                          ? Icons.flag_outlined
                                          : Icons.arrow_forward_rounded,
                                      enabled: true,
                                      onTap: isLastQuestionInRound
                                          ? _onFinishRoundPressed
                                          : _onNextQuestionPressed,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _onNextQuestionPressed() async {
    final res = controller.lastResult;
    final currentQid = controller.question?.questionId;

    if (currentQid != null && !_roundSeenIds.contains(currentQid)) {
      _roundSeenIds.add(currentQid);
    }

    if (res != null) {
      _roundIndex += 1;
      _roundPoints += res.pointsEarned;
      _roundAttempts += controller.attemptNo;

      if (controller.gaveUpThisQuestion) {
        _roundGiveUps += 1;
      } else if (res.isCorrect) {
        _roundCorrect += 1;
      }
    }

    if (_roundIndex >= _roundSize) {
      _showRoundSummaryDialog();
      _roundIndex = 0;
      _roundPoints = 0;
      _roundAttempts = 0;
      _roundCorrect = 0;
      _roundGiveUps = 0;
      _roundSeenIds.clear();
    }

    try {
      await controller.loadNextQuestion(
        userId: widget.userId,
        excludeIds: _roundSeenIds.join(','),
      );
    } catch (_) {
      await controller.loadNextQuestion(userId: widget.userId);
    }
  }

  Future<void> _onFinishRoundPressed() async {
    final res = controller.lastResult;
    final currentQid = controller.question?.questionId;

    if (currentQid != null && !_roundSeenIds.contains(currentQid)) {
      _roundSeenIds.add(currentQid);
    }

    if (res != null) {
      _roundIndex += 1;
      _roundPoints += res.pointsEarned;
      _roundAttempts += controller.attemptNo;

      if (controller.gaveUpThisQuestion) {
        _roundGiveUps += 1;
      } else if (res.isCorrect) {
        _roundCorrect += 1;
      }
    }

    final playAnother = await _showRoundSummaryDialog();

    _roundIndex = 0;
    _roundPoints = 0;
    _roundAttempts = 0;
    _roundCorrect = 0;
    _roundGiveUps = 0;
    _roundSeenIds.clear();

    if (!mounted) return;

    if (playAnother == true) {
      try {
        await controller.loadNextQuestion(
          userId: widget.userId,
          excludeIds: _roundSeenIds.join(','),
        );
      } catch (_) {
        await controller.loadNextQuestion(userId: widget.userId);
      }
    } else {
      Navigator.pop(context);
    }
  }

  void _scheduleRevealAnswerIfNeeded() {
    if (_revealAnswer || _revealScheduled) return;

    _revealScheduled = true;
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      setState(() {
        _revealAnswer = true;
      });
    });
  }
}

class _TopGameBar extends StatelessWidget {
  final String roundText;
  final int attemptNo;
  final int maxAttempts;

  const _TopGameBar({
    required this.roundText,
    required this.attemptNo,
    required this.maxAttempts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: AttemptsIndicator(
              attemptNo: attemptNo,
              maxAttempts: maxAttempts,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: FluentzColors.lightBlue.withOpacity(0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              roundText,
              style: const TextStyle(
                color: FluentzColors.navy,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  final String prompt;

  const _PromptCard({
    required this.prompt,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            FluentzColors.navy,
            FluentzColors.accent,
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: FluentzColors.navy.withOpacity(0.15),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Text(
        prompt,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 17,
          height: 1.3,
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionLabel({
    required this.icon,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: FluentzColors.navy),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: FluentzColors.navy,
            fontWeight: FontWeight.w900,
            fontSize: 14.5,
          ),
        ),
      ],
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool enabled;
  final bool loading;
  final VoidCallback? onTap;

  const _PrimaryActionButton({
    required this.text,
    required this.icon,
    required this.enabled,
    this.loading = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: enabled
                ? const [FluentzColors.accent, FluentzColors.navy]
                : [
                    FluentzColors.surfaceAlt,
                    FluentzColors.surfaceAlt,
                  ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: FluentzColors.border),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: FluentzColors.accent.withOpacity(0.22),
                    blurRadius: 22,
                    offset: const Offset(0, 12),
                  ),
                ]
              : [],
        ),
        child: Center(
          child: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      text,
                      style: TextStyle(
                        color: enabled ? Colors.white : FluentzColors.textSecondary,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _SecondaryActionButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;

  const _SecondaryActionButton({
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: FluentzColors.navy,
        backgroundColor: Colors.white.withOpacity(0.90),
        side: BorderSide(color: FluentzColors.navy.withOpacity(0.10)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18),
      ),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
    );
  }
}

enum _StatusTone { success, danger }

class _InlineStatus extends StatelessWidget {
  final IconData icon;
  final String text;
  final _StatusTone tone;

  const _InlineStatus({
    required this.icon,
    required this.text,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final bg = tone == _StatusTone.success
        ? Colors.green.withOpacity(0.12)
        : Colors.red.withOpacity(0.11);

    final fg = tone == _StatusTone.success
        ? Colors.green.shade700
        : Colors.red.shade700;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withOpacity(0.12)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}