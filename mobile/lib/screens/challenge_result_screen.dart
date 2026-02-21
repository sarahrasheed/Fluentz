// challenge_result_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/daily_challenge_provider.dart';
import '../l10n/dc_strings.dart';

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

    if (total == 0) {
      title = s.resultNoQuestionsTitle;
      subtitle = s.resultNoQuestionsSubtitle;
      icon = Icons.chat_bubble_outline;
    } else if (percent >= 85) {
      title = s.resultExcellentTitle;
      subtitle = s.resultExcellentSubtitle;
      icon = Icons.emoji_events;
    } else if (percent >= 60) {
      title = s.resultGoodJobTitle;
      subtitle = s.resultGoodJobSubtitle;
      icon = Icons.thumb_up;
    } else {
      title = s.resultKeepGoingTitle;
      subtitle = s.resultKeepGoingSubtitle;
      icon = Icons.local_fire_department;
    }

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.resultsTitle),
          centerTitle: true,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _HeaderCard(
                title: title,
                subtitle: subtitle,
                icon: icon,
                streak: streak,
                totalPoints: totalPoints,
                s: s,
              ),
              const SizedBox(height: 14),
              _ScoreCard(
                correct: correct,
                total: total,
                percent: percent,
                s: s,
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      label: s.pointsGained,

                      value: total == 0 ? "-" : "+$pointsGained",
                      icon: Icons.stars,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      label: s.streakLabel,
                      value: "🔥 $streak",
                      icon: Icons.local_fire_department,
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
              ),

              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _backHomeAndRefresh(context),
                  icon: const Icon(Icons.home),
                  label: Text(s.backToHome),
                ),
              ),
              const SizedBox(height: 10),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => _backHomeAndRefresh(context),
                  child: Text(s.done),
                ),
              ),
            ],
          ),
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

  const _HeaderCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.streak,
    required this.totalPoints,
    required this.s,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              child: Icon(icon),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill("🔥 ${s.streakLabel}: $streak"),
                      _pill("🏆 ${s.totalPointsLabel}: $totalPoints"),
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

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Colors.black.withOpacity(0.06),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  final int correct;
  final int total;
  final int percent;
  final DCStrings s;

  const _ScoreCard({
    required this.correct,
    required this.total,
    required this.percent,
    required this.s,
  });

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : (correct / total);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            SizedBox(
              width: 92,
              height: 92,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: value,
                    strokeWidth: 9,
                  ),
                  Text(
                    "$percent%",
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.yourScoreLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                    total == 0 ? "-" : "$correct / $total ${s.correctSuffix}",
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    total == 0 ? s.resultNoQuestionsBody : s.resultHasQuestionsBody,
                    style: const TextStyle(fontSize: 13),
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

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
