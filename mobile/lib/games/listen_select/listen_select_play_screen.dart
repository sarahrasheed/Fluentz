// lib/games/screens/listen_select_play_screen.dart
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';

import 'package:mobile/theme/fluentz_colors.dart';
import '../../widgets/attempts_indicator.dart';
import 'listen_select_controller.dart';
import 'option_tile.dart';

class ListenSelectPlayScreen extends StatefulWidget {
  final String userId;

  const ListenSelectPlayScreen({
    super.key,
    required this.userId,
  });

  @override
  State<ListenSelectPlayScreen> createState() => _ListenSelectPlayScreenState();
}

class _ListenSelectPlayScreenState extends State<ListenSelectPlayScreen> {
  late final ListenSelectController controller;
  final AudioPlayer _player = AudioPlayer();

  bool _revealAnswer = false;
  bool _revealScheduled = false;
  String? _lastQuestionId;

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
    controller = ListenSelectController();
    _roundSeenIds.clear();
    controller.loadNextQuestion(userId: widget.userId);
  }

  @override
  void dispose() {
    _player.stop();
    _player.dispose();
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          backgroundColor: Colors.white,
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
                style: TextStyle(
                  color: FluentzColors.navy.withOpacity(0.72),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ...summaryLines.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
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
              child: Text(
                'Back to games',
                style: TextStyle(
                  color: FluentzColors.navy.withOpacity(0.65),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: FluentzColors.navy,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => Navigator.pop(context, true),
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

  Widget _statusLine() {
    if (controller.errorMessage != null) {
      return _InlineStatus(
        icon: Icons.error_outline_rounded,
        text: controller.errorMessage!,
        tone: _StatusTone.danger,
      );
    }

    final res = controller.lastResult;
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

  Future<void> _playAudio(String? rawUrl) async {
    if (rawUrl == null || rawUrl.trim().isEmpty) return;

    try {
      final url = rawUrl.replaceFirst("127.0.0.1", "10.0.2.2");
      await _player.stop();
      await _player.play(UrlSource(url));
    } catch (e) {
      debugPrint("Audio error: $e");
      debugPrint("AUDIO URL = $rawUrl");
    }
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
        }

        final isOutOfAttemptsWrong = isWrong && !controller.hasAttemptsLeft;
        final showAnswerNow = controller.gaveUpThisQuestion || _revealAnswer;

        if (isOutOfAttemptsWrong && !controller.gaveUpThisQuestion) {
          _scheduleRevealAnswerIfNeeded();
        }

        final q = controller.question;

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
              'Listen & Select',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          body: controller.loading
              ? const Center(child: CircularProgressIndicator())
              : (!controller.hasQuestion)
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          controller.errorMessage ?? 'No question loaded.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: FluentzColors.navy.withOpacity(0.7),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  : Stack(
                      children: [
                        const _SoftBackgroundDecor(),
                        SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            child: Column(
                              children: [
                                _TopSummaryBar(
                                  roundText: '${_roundIndex + 1}/$_roundSize',
                                  pointsText: '$_roundPoints pts',
                                  attemptNo: controller.attemptNo,
                                  maxAttempts: controller.maxAttempts,
                                ),
                                const SizedBox(height: 12),

                                _PromptCard(prompt: q!.prompt),
                                const SizedBox(height: 10),

                                _AudioCard(
                                  enabled: q.audioUrl != null && !controller.loading,
                                  onPlay: () => _playAudio(q.audioUrl),
                                ),
                                const SizedBox(height: 10),

                                _statusLine(),
                                if (_statusLine() is! SizedBox) const SizedBox(height: 10),

                                Builder(
                                  builder: (context) {
                                    final String correctText = controller.gaveUpThisQuestion
                                        ? (controller.revealedCorrectOption?.text ??
                                            controller.lastResult?.correctOption?.text ??
                                            '')
                                        : ((isOutOfAttemptsWrong && showAnswerNow)
                                            ? (controller.lastResult?.correctOption?.text ?? '')
                                            : '');

                                    if (correctText.trim().isEmpty) {
                                      return const SizedBox.shrink();
                                    }

                                    return Column(
                                      children: [
                                        _CorrectAnswerCard(text: correctText),
                                        const SizedBox(height: 10),
                                      ],
                                    );
                                  },
                                ),

                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: _cardDecoration(),
                                    child: ListView.separated(
                                      itemCount: q.options.length,
                                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                                      itemBuilder: (context, i) {
                                        return OptionTile(
                                          text: q.options[i].text,
                                          selected: controller.selectedIndex == i,
                                          disabled: controller.submitting || isQuestionFinished,
                                          onTap: () => controller.selectOption(i),
                                        );
                                      },
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 12),

                                if (!isQuestionFinished) ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SizedBox(
                                          height: 50,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(18),
                                            onTap: (controller.submitting ||
                                                    controller.selectedIndex == null)
                                                ? null
                                                : () async {
                                                    await controller.submit(
                                                      userId: widget.userId,
                                                    );
                                                  },
                                            child: Ink(
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: (controller.submitting ||
                                                          controller.selectedIndex == null)
                                                      ? [
                                                          FluentzColors.surfaceAlt,
                                                          FluentzColors.surfaceAlt,
                                                        ]
                                                      : const [
                                                          FluentzColors.accent,
                                                          FluentzColors.navy,
                                                        ],
                                                ),
                                                borderRadius: BorderRadius.circular(18),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: FluentzColors.accent.withOpacity(0.20),
                                                    blurRadius: 18,
                                                    offset: const Offset(0, 10),
                                                  ),
                                                ],
                                              ),
                                              child: Center(
                                                child: controller.submitting
                                                    ? const SizedBox(
                                                        height: 18,
                                                        width: 18,
                                                        child: CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: Colors.white,
                                                        ),
                                                      )
                                                    : Text(
                                                        'Submit',
                                                        style: TextStyle(
                                                          color: (controller.selectedIndex == null)
                                                              ? FluentzColors.navy.withOpacity(0.45)
                                                              : Colors.white,
                                                          fontWeight: FontWeight.w900,
                                                          letterSpacing: 0.2,
                                                        ),
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        height: 50,
                                        child: OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: FluentzColors.navy.withOpacity(0.7),
                                            side: BorderSide(
                                              color: FluentzColors.navy.withOpacity(0.10),
                                            ),
                                            backgroundColor: Colors.white.withOpacity(0.92),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(18),
                                            ),
                                          ),
                                          onPressed: controller.submitting
                                              ? null
                                              : () async {
                                                  await controller.giveUp(
                                                    userId: widget.userId,
                                                  );
                                                },
                                          child: const Text(
                                            'Give up',
                                            style: TextStyle(fontWeight: FontWeight.w900),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ] else ...[
                                  SizedBox(
                                    width: double.infinity,
                                    height: 52,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isLastQuestionInRound
                                            ? FluentzColors.navy
                                            : FluentzColors.accent,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(18),
                                        ),
                                      ),
                                      onPressed: isLastQuestionInRound
                                          ? _onFinishRoundPressed
                                          : _onNextQuestionPressed,
                                      icon: Icon(
                                        isLastQuestionInRound
                                            ? Icons.flag_outlined
                                            : Icons.arrow_forward_rounded,
                                      ),
                                      label: Text(
                                        isLastQuestionInRound
                                            ? 'Finish round'
                                            : 'Next question',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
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

      final attemptsUsed =
          controller.gaveUpThisQuestion ? controller.attemptNo : controller.lastAttemptUsed;
      _roundAttempts += attemptsUsed;

      if (controller.gaveUpThisQuestion) {
        _roundGiveUps += 1;
      } else if (res.isCorrect) {
        _roundCorrect += 1;
      }
    } else if (controller.gaveUpThisQuestion) {
      _roundIndex += 1;
      _roundGiveUps += 1;
      _roundAttempts += controller.lastAttemptUsed;
    }

    await controller.loadNextQuestion(
      userId: widget.userId,
      excludeIds: _roundSeenIds.join(','),
    );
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

      final attemptsUsed =
          controller.gaveUpThisQuestion ? controller.attemptNo : controller.lastAttemptUsed;
      _roundAttempts += attemptsUsed;

      if (controller.gaveUpThisQuestion) {
        _roundGiveUps += 1;
      } else if (res.isCorrect) {
        _roundCorrect += 1;
      }
    } else if (controller.gaveUpThisQuestion) {
      _roundIndex += 1;
      _roundGiveUps += 1;
      _roundAttempts += controller.lastAttemptUsed;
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
      await controller.loadNextQuestion(
        userId: widget.userId,
        excludeIds: _roundSeenIds.join(','),
      );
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

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white.withOpacity(0.94),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 18,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }
}

class _TopSummaryBar extends StatelessWidget {
  final String roundText;
  final String pointsText;
  final int attemptNo;
  final int maxAttempts;

  const _TopSummaryBar({
    required this.roundText,
    required this.pointsText,
    required this.attemptNo,
    required this.maxAttempts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(20),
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
          AttemptsIndicator(
            attemptNo: attemptNo,
            maxAttempts: maxAttempts,
          ),
          const Spacer(),
          _MiniPill(
            icon: Icons.flag_outlined,
            text: roundText,
            color: FluentzColors.lightBlue,
          ),
          const SizedBox(width: 8),
          _MiniPill(
            icon: Icons.stars_rounded,
            text: pointsText,
            color: FluentzColors.hotYellow,
            navyText: true,
          ),
        ],
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  final String prompt;

  const _PromptCard({required this.prompt});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Text(
        prompt,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: FluentzColors.navy,
          fontWeight: FontWeight.w900,
          fontSize: 16,
          height: 1.25,
        ),
      ),
    );
  }
}

class _AudioCard extends StatelessWidget {
  final bool enabled;
  final VoidCallback onPlay;

  const _AudioCard({
    required this.enabled,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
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
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: enabled
                  ? FluentzColors.accent.withOpacity(0.12)
                  : FluentzColors.navy.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.volume_up_rounded,
              color: enabled ? FluentzColors.accent : FluentzColors.navy.withOpacity(0.45),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              enabled ? 'Tap play to listen' : 'Audio not available',
              style: TextStyle(
                color: FluentzColors.navy.withOpacity(0.65),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 42,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: FluentzColors.navy,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: enabled ? onPlay : null,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text(
                'Play',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CorrectAnswerCard extends StatelessWidget {
  final String text;

  const _CorrectAnswerCard({required this.text});

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: FluentzColors.hotYellow.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.lightbulb_outline,
              color: FluentzColors.navy,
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
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: FluentzColors.lightYellow.withOpacity(0.45),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
              ),
              child: Text(
                text,
                style: const TextStyle(
                  color: FluentzColors.navy,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final bool navyText;

  const _MiniPill({
    required this.icon,
    required this.text,
    required this.color,
    this.navyText = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = navyText ? FluentzColors.navy : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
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
    final Color base =
        tone == _StatusTone.success ? FluentzColors.success : FluentzColors.error;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: base.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: base.withOpacity(0.16)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: base),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: FluentzColors.navy,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SoftBackgroundDecor extends StatelessWidget {
  const _SoftBackgroundDecor();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -35,
            child: _Bubble(
              size: 160,
              color: FluentzColors.hotYellow.withOpacity(0.16),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -40,
            child: _Bubble(
              size: 210,
              color: FluentzColors.lightBlue.withOpacity(0.14),
            ),
          ),
          Positioned(
            top: 250,
            left: -30,
            child: _Bubble(
              size: 120,
              color: FluentzColors.purple.withOpacity(0.10),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final Color color;

  const _Bubble({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}