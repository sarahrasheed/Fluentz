import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/daily_challenge_provider.dart';
import '../l10n/dc_strings.dart';
import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';

class ChallengeResultScreen extends StatelessWidget {
  const ChallengeResultScreen({super.key});

  int _toInt(dynamic v) => v is int ? v : int.tryParse(v.toString()) ?? 0;

  Future<void> _backHomeAndRefresh(BuildContext context) async {
    try {
      await context.read<DailyChallengeProvider>().loadChallenge();
    } catch (_) {}

    if (context.mounted) {
      Navigator.popUntil(context, (route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DailyChallengeProvider>();
    final s = DCStrings(p.uiLang);
    final isRtl = p.uiLang == "ar";

    final result = (ModalRoute.of(context)?.settings.arguments as Map?) ?? {};

    final int correct = _toInt(result['correct_count']);
    final int total = _toInt(result['total_questions']);
    final int pointsGained = _toInt(result['points_gained']);
    final int totalPoints = _toInt(result['total_points']);
    final int streak = _toInt(result['streak']);

    final double ratio = total == 0 ? 0 : (correct / total);
    final int percent = (ratio * 100).round();

    String title;
    String subtitle;
    IconData icon;
    Color heroTint;

    if (total == 0) {
      title = s.resultNoQuestionsTitle;
      subtitle = s.resultNoQuestionsSubtitle;
      icon = Icons.chat_bubble_outline_rounded;
      heroTint = FluentzColors.lightBlue;
    } else if (percent >= 85) {
      title = s.resultExcellentTitle;
      subtitle = s.resultExcellentSubtitle;
      icon = Icons.emoji_events_rounded;
      heroTint = FluentzColors.hotYellow;
    } else if (percent >= 60) {
      title = s.resultGoodJobTitle;
      subtitle = s.resultGoodJobSubtitle;
      icon = Icons.thumb_up_alt_rounded;
      heroTint = FluentzColors.lightBlue;
    } else {
      title = s.resultKeepGoingTitle;
      subtitle = s.resultKeepGoingSubtitle;
      icon = Icons.local_fire_department_rounded;
      heroTint = FluentzColors.pink;
    }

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
          centerTitle: true,
          title: Text(
            s.resultsTitle,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: FluentzColors.navy,
            ),
          ),
        ),
        body: Stack(
          children: [
            const BackgroundBlobs(),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                children: [
                  _HeaderCard(
                    title: title,
                    subtitle: subtitle,
                    icon: icon,
                    streak: streak,
                    totalPoints: totalPoints,
                    s: s,
                    tint: heroTint,
                  ),
                  const SizedBox(height: 14),

                  _ScoreCard(
                    correct: correct,
                    total: total,
                    percent: percent,
                    s: s,
                    tint: heroTint,
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: _StatTile(
                          label: s.pointsGained,
                          value: total == 0 ? "-" : "+$pointsGained",
                          icon: Icons.stars_rounded,
                          tint: FluentzColors.purple,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatTile(
                          label: s.streakLabel,
                          value: "🔥 $streak",
                          icon: Icons.local_fire_department_rounded,
                          tint: FluentzColors.hotYellow,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  _StatTile(
                    label: s.totalPointsLabel,
                    value: "$totalPoints",
                    icon: Icons.workspace_premium_rounded,
                    tint: heroTint,
                    fullWidth: true,
                  ),

                  const SizedBox(height: 18),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: _PrimaryButton(
                      text: s.backToHome,
                      icon: Icons.home_rounded,
                      onTap: () => _backHomeAndRefresh(context),
                    ),
                  ),
                  const SizedBox(height: 10),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: FluentzColors.navy,
                        side: BorderSide(
                          color: FluentzColors.navy.withOpacity(0.10),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        backgroundColor: Colors.white.withOpacity(0.92),
                        elevation: 0,
                      ),
                      onPressed: () => _backHomeAndRefresh(context),
                      child: Text(
                        s.done,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final int streak;
  final int totalPoints;
  final DCStrings s;
  final Color tint;

  const _HeaderCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.streak,
    required this.totalPoints,
    required this.s,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.96),
            tint.withOpacity(0.10),
          ],
        ),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [
                    tint.withOpacity(0.95),
                    FluentzColors.navy,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: tint.withOpacity(0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.navy,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: FluentzColors.navy.withOpacity(0.68),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _miniPill(
                        text: "${s.streakLabel}: $streak",
                        icon: Icons.local_fire_department_rounded,
                        bg: FluentzColors.hotYellow.withOpacity(0.22),
                      ),
                      _miniPill(
                        text: "${s.totalPointsLabel}: $totalPoints",
                        icon: Icons.workspace_premium_rounded,
                        bg: FluentzColors.purple.withOpacity(0.18),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _miniPill({
    required String text,
    required IconData icon,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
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

class _ScoreCard extends StatelessWidget {
  final int correct;
  final int total;
  final int percent;
  final DCStrings s;
  final Color tint;

  const _ScoreCard({
    required this.correct,
    required this.total,
    required this.percent,
    required this.s,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : (correct / total);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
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
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            SizedBox(
              width: 98,
              height: 98,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 98,
                    height: 98,
                    child: CircularProgressIndicator(
                      value: value,
                      strokeWidth: 10,
                      backgroundColor:
                          FluentzColors.lightYellow.withOpacity(0.65),
                      valueColor: AlwaysStoppedAnimation<Color>(tint),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: FluentzColors.navy.withOpacity(0.08),
                      ),
                    ),
                    child: Text(
                      "$percent%",
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: FluentzColors.navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.yourScoreLabel,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.navy.withOpacity(0.60),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    total == 0 ? "-" : "$correct / $total ${s.correctSuffix}",
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    total == 0
                        ? s.resultNoQuestionsBody
                        : s.resultHasQuestionsBody,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: FluentzColors.navy.withOpacity(0.68),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool fullWidth;
  final Color tint;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    this.fullWidth = false,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                color: tint.withOpacity(0.18),
                border: Border.all(color: FluentzColors.navy.withOpacity(0.06)),
              ),
              child: Icon(icon, color: FluentzColors.navy, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.navy.withOpacity(0.58),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.navy,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final VoidCallback onTap;

  const _PrimaryButton({
    required this.text,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              FluentzColors.navy,
              FluentzColors.lightBlue,
            ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: FluentzColors.navy.withOpacity(0.05)),
          boxShadow: [
            BoxShadow(
              color: FluentzColors.navy.withOpacity(0.18),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              text,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: Colors.white,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}