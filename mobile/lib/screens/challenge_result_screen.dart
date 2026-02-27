// challenge_result_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/daily_challenge_provider.dart';
import '../l10n/dc_strings.dart';

// ✅ عدّل المسار حسب مكان ملف الألوان عندك
import '../theme/fluentz_colors.dart';

class ChallengeResultScreen extends StatelessWidget {
  const ChallengeResultScreen({super.key});

  int _toInt(dynamic v) => v is int ? v : int.tryParse(v.toString()) ?? 0;

  Future<void> _backHomeAndRefresh(BuildContext context) async {
    // ✅ اعملي refresh أولاً (آمن أكثر مع Provider)
    try {
      await context.read<DailyChallengeProvider>().loadChallenge();
    } catch (_) {
      // ignore
    }

    // ارجعي للهوم
    if (context.mounted) {
      Navigator.popUntil(context, (route) => route.isFirst);
    }
  }

  BoxDecoration _premiumCard() {
    return BoxDecoration(
      color: FluentzColors.surface,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: FluentzColors.border),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.07),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
    );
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

    // ✅ status based colors
    Color heroAccent;

    if (total == 0) {
      title = s.resultNoQuestionsTitle;
      subtitle = s.resultNoQuestionsSubtitle;
      icon = Icons.chat_bubble_outline;
      heroAccent = FluentzColors.lightBlue;
    } else if (percent >= 85) {
      title = s.resultExcellentTitle;
      subtitle = s.resultExcellentSubtitle;
      icon = Icons.emoji_events;
      heroAccent = FluentzColors.accent;
    } else if (percent >= 60) {
      title = s.resultGoodJobTitle;
      subtitle = s.resultGoodJobSubtitle;
      icon = Icons.thumb_up;
      heroAccent = FluentzColors.success;
    } else {
      title = s.resultKeepGoingTitle;
      subtitle = s.resultKeepGoingSubtitle;
      icon = Icons.local_fire_department;
      heroAccent = FluentzColors.warning;
    }

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: FluentzColors.bgMain,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            s.resultsTitle,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: FluentzColors.textPrimary,
            ),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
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
                accent: heroAccent,
              ),
              const SizedBox(height: 14),

              _ScoreCard(
                correct: correct,
                total: total,
                percent: percent,
                s: s,
                accent: heroAccent,
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      label: s.pointsGained,
                      value: total == 0 ? "-" : "+$pointsGained",
                      icon: Icons.stars,
                      tint: FluentzColors.purple,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      label: s.streakLabel,
                      value: "🔥 $streak",
                      icon: Icons.local_fire_department,
                      tint: FluentzColors.hotYellow,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              _StatTile(
                label: s.totalPointsLabel,
                value: "$totalPoints",
                icon: Icons.emoji_events_outlined,
                fullWidth: true,
                tint: FluentzColors.accent,
              ),

              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: _GradientButton(
                  enabled: true,
                  text: s.backToHome,
                  icon: Icons.home,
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
                    side: const BorderSide(color: FluentzColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    backgroundColor: FluentzColors.surface,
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
      ),
    );
  }
}

// -------------------------
// Header card (Premium)
// -------------------------
class _HeaderCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final int streak;
  final int totalPoints;
  final DCStrings s;
  final Color accent;

  const _HeaderCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.streak,
    required this.totalPoints,
    required this.s,
    required this.accent,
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
            FluentzColors.surface,
            accent.withOpacity(0.08),
          ],
        ),
        border: Border.all(color: FluentzColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [accent.withOpacity(0.95), FluentzColors.navy],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: FluentzColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill("🔥 ${s.streakLabel}: $streak",
                          bg: FluentzColors.hotYellow.withOpacity(0.22)),
                      _pill("🏆 ${s.totalPointsLabel}: $totalPoints",
                          bg: FluentzColors.purple.withOpacity(0.22)),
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

  static Widget _pill(String text, {required Color bg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: bg,
        border: Border.all(color: FluentzColors.border),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: FluentzColors.textPrimary,
        ),
      ),
    );
  }
}

// -------------------------
// Score card (Premium)
// -------------------------
class _ScoreCard extends StatelessWidget {
  final int correct;
  final int total;
  final int percent;
  final DCStrings s;
  final Color accent;

  const _ScoreCard({
    required this.correct,
    required this.total,
    required this.percent,
    required this.s,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : (correct / total);

    return Container(
      decoration: BoxDecoration(
        color: FluentzColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FluentzColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              height: 96,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: value,
                    strokeWidth: 10,
                    backgroundColor: FluentzColors.surfaceAlt,
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: FluentzColors.surface,
                      border: Border.all(color: FluentzColors.border),
                    ),
                    child: Text(
                      "$percent%",
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: FluentzColors.textPrimary,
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
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    total == 0 ? "-" : "$correct / $total ${s.correctSuffix}",
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    total == 0 ? s.resultNoQuestionsBody : s.resultHasQuestionsBody,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: FluentzColors.textSecondary,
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

// -------------------------
// Stat tile (Premium)
// -------------------------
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
        color: FluentzColors.surface,
        borderRadius: BorderRadius.circular(22),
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
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: tint.withOpacity(0.18),
                border: Border.all(color: FluentzColors.border),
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
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.textPrimary,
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

// -------------------------
// Gradient button (Premium)
// -------------------------
class _GradientButton extends StatelessWidget {
  final bool enabled;
  final String text;
  final IconData icon;
  final VoidCallback onTap;

  const _GradientButton({
    required this.enabled,
    required this.text,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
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
          boxShadow: [
            BoxShadow(
              color: FluentzColors.accent.withOpacity(0.22),
              blurRadius: 22,
              offset: const Offset(0, 12),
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