import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'ErrorsBreakdownCard.dart';

class SessionReportScreen extends StatelessWidget {
  final String receiverName;
  final String sessionId;
  final Map<String, dynamic> summary;

  const SessionReportScreen({
    super.key,
    required this.receiverName,
    required this.sessionId,
    required this.summary,
  });

  int _i(String k) {
    final v = summary[k];
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? "") ?? 0;
  }

  double _safeDiv(num a, num b) => b == 0 ? 0 : a / b;
  double _clamp(double v, double min, double max) => v < min ? min : (v > max ? max : v);

  String _shortId(String id) {
    if (id.length <= 12) return id;
    return "${id.substring(0, 12)}…";
  }

  // ---------- Core Metrics (0..100) ----------
  double _accuracyScore(int totalErrors, int messagesSent) {
    final m = messagesSent <= 0 ? 1 : messagesSent;
    final errPerMsg = _safeDiv(totalErrors, m);
    final score = 100 - (errPerMsg * 18);
    return _clamp(score.toDouble(), 0, 100);
  }

  double _independenceScore(int hintsUsed, int messagesSent) {
    final m = messagesSent <= 0 ? 1 : messagesSent;
    final hintRate = _safeDiv(hintsUsed, m);
    final score = 100 - (hintRate * 25);
    return _clamp(score.toDouble(), 0, 100);
  }

  double _improvementScore({
    required int retryTotal,
    required int retryImproved,
    required int retrySentencesFallback,
  }) {
    final total = retryTotal > 0 ? retryTotal : retrySentencesFallback;
    if (total <= 0) return 60; // Neutral when no data
    final improved = retryImproved <= 0 ? 0 : retryImproved;
    final rate = _clamp(improved / total, 0, 1);
    return _clamp(rate * 100, 0, 100);
  }

  // Session-only report: Consistency needs history => neutral.
  double _consistencyScoreSessionOnly() => 60;

  // ---------- UI Helpers ----------
  String _labelForScore(double score) {
    if (score >= 85) return "Excellent";
    if (score >= 70) return "Good";
    if (score >= 55) return "Fair";
    return "Needs work";
  }

  Color _accentForScore(double score) {
    if (score >= 85) return FluentzColors.success;
    if (score >= 70) return FluentzColors.lightBlue;
    if (score >= 55) return FluentzColors.hotYellow;
    return FluentzColors.pink;
  }

  String _tipForMetric(String metricKey, double score) {
    switch (metricKey) {
      case "accuracy":
        if (score >= 85) return "استمر—كتابتك دقيقة 👌";
        if (score >= 70) return "ركز على الترقيم + جمل أقصر.";
        return "خلي الرسالة أبسط، وراجع الكلمات قبل الإرسال.";
      case "improvement":
        if (score >= 85) return "ممتاز! تتعلم بسرعة من التصحيح 🔥";
        if (score >= 70) return "جرب تعيد نفس الفكرة بجملة ثانية.";
        return "بعد التصحيح، ركّز على نفس القاعدة وجرب مرة ثانية.";
      case "independence":
        if (score >= 85) return "اعتمادك على نفسك عالي 💪";
        if (score >= 70) return "حاول تحل قبل ما تطلب Hint.";
        return "اعطي نفسك 10 ثواني تفكير قبل طلب التلميح.";
      case "consistency":
        return "الثبات يحتاج 3+ جلسات لقياسه بدقة.";
      default:
        return "";
    }
  }

  Widget _sectionTitle(String t) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 10),
    child: Text(
      t,
      style: TextStyle(
        color: Colors.black.withOpacity(0.85),
        fontSize: 14,
        fontWeight: FontWeight.w900,
      ),
    ),
  );

  Widget _chip(String text, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.black.withOpacity(0.06)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: FluentzColors.navy.withOpacity(0.8)),
          const SizedBox(width: 6),
        ],
        Text(
          text,
          style: TextStyle(
            color: Colors.black.withOpacity(0.75),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );

  Widget _statTile({
    required IconData icon,
    required String title,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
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
              color: accent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.black.withOpacity(0.65),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: TextStyle(
                    color: Colors.black.withOpacity(0.90),
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ✅ Wide metric card (NO overflow + premium)
  Widget _metricCardWide({
    required IconData icon,
    required String title,
    required String subtitle,
    required double score,
    required String metricKey,
    String? extraLine,
    bool neutral = false,
  }) {
    final label = neutral ? "Neutral" : _labelForScore(score);
    final accent = neutral ? Colors.grey.shade700 : _accentForScore(score);
    final displayScore = neutral ? "—" : "${score.toStringAsFixed(0)}%";
    final tip = _tipForMetric(metricKey, score);
    final progress = neutral ? 0.6 : _clamp(score / 100, 0, 1);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon box
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accent),
          ),
          const SizedBox(width: 12),

          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title + badge
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.black.withOpacity(0.85),
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: accent.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: accent.withOpacity(0.18)),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          color: Colors.black.withOpacity(0.75),
                          fontWeight: FontWeight.w900,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.black.withOpacity(0.55),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    height: 1.2,
                  ),
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Text(
                      displayScore,
                      style: TextStyle(
                        color: Colors.black.withOpacity(0.90),
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          backgroundColor: FluentzColors.surfaceAlt,
                          valueColor: AlwaysStoppedAnimation(accent),
                        ),
                      ),
                    ),
                  ],
                ),

                if (extraLine != null && extraLine.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: FluentzColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: FluentzColors.border),
                    ),
                    child: Text(
                      extraLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.black.withOpacity(0.70),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 10),

                Text(
                  tip,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.black.withOpacity(0.65),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = FluentzColors.lightYellow;

    final messagesSent = _i("messages_sent");
    final hints = _i("hints_used");
    final senderFix = _i("sender_fix_tries");
    final receiverFix = _i("receiver_fix_tries");
    final retries = _i("retry_sentences");

    final g = _i("grammar_errors");
    final s = _i("spelling_errors");
    final p = _i("punctuation_errors");
    final w = _i("word_choice_errors");
    final total = _i("total_errors");

    // Optional improvement fields from backend
    final retryTotal = _i("retry_total");
    final retryImproved = _i("retry_improved");

    // Compute metrics
    final accuracy = _accuracyScore(total, messagesSent);
    final independence = _independenceScore(hints, messagesSent);
    final improvement = _improvementScore(
      retryTotal: retryTotal,
      retryImproved: retryImproved,
      retrySentencesFallback: retries,
    );

    // Consistency neutral here
    final consistency = _consistencyScoreSessionOnly();

    String errorsPerMsgText() {
      final m = messagesSent <= 0 ? 1 : messagesSent;
      final epm = _safeDiv(total, m);
      return "Errors per message: ${epm.toStringAsFixed(2)}";
    }

    String hintsPerMsgText() {
      final m = messagesSent <= 0 ? 1 : messagesSent;
      final hpm = _safeDiv(hints, m);
      return "Hints per message: ${hpm.toStringAsFixed(2)}";
    }

    String improvementText() {
      final t = retryTotal > 0 ? retryTotal : retries;
      if (t <= 0) return "No retry attempts in this session";
      if (retryTotal > 0) return "Improved retries: $retryImproved / $retryTotal";
      return "Retry sentences: $retries (add retry_improved for better scoring)";
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black.withOpacity(0.85)),
        title: Text(
          "Conversation Insights",
          style: TextStyle(
            color: Colors.black.withOpacity(0.88),
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.black.withOpacity(0.06)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "You ↔ $receiverName",
                    style: TextStyle(
                      color: Colors.black.withOpacity(0.88),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _chip("Session: ${_shortId(sessionId)}", icon: Icons.tag),
                      _chip("Messages: $messagesSent", icon: Icons.message_outlined),
                      _chip("Errors: $total", icon: Icons.rule),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ✅ NEW: Learning metrics as full-width list (premium + no overflow)
            _sectionTitle("Learning metrics (this session)"),
            _metricCardWide(
              icon: Icons.gps_fixed,
              title: "Accuracy",
              subtitle: "How correct your messages were",
              score: accuracy,
              metricKey: "accuracy",
              extraLine: errorsPerMsgText(),
            ),
            const SizedBox(height: 10),
            _metricCardWide(
              icon: Icons.trending_up,
              title: "Improvement",
              subtitle: "Did you get better after correction?",
              score: improvement,
              metricKey: "improvement",
              extraLine: improvementText(),
            ),
            const SizedBox(height: 10),
            _metricCardWide(
              icon: Icons.self_improvement,
              title: "Independence",
              subtitle: "How much you relied on hints",
              score: independence,
              metricKey: "independence",
              extraLine: hintsPerMsgText(),
            ),
            const SizedBox(height: 10),
            _metricCardWide(
              icon: Icons.show_chart,
              title: "Consistency",
              subtitle: "Stability across sessions",
              score: consistency,
              metricKey: "consistency",
              extraLine: "Shown in the comparison report (needs history)",
              neutral: true,
            ),

            const SizedBox(height: 18),

            _sectionTitle("Session activity"),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.15,
              children: [
                _statTile(
                  icon: Icons.message_outlined,
                  title: "Messages sent",
                  value: "$messagesSent",
                  accent: FluentzColors.navy,
                ),
                _statTile(
                  icon: Icons.lightbulb_outline,
                  title: "Hints used",
                  value: "$hints",
                  accent: FluentzColors.hotYellow,
                ),
                _statTile(
                  icon: Icons.auto_fix_high,
                  title: "Fix tries (you)",
                  value: "$senderFix",
                  accent: FluentzColors.purple,
                ),
                _statTile(
                  icon: Icons.school_outlined,
                  title: "Fix tries (partner)",
                  value: "$receiverFix",
                  accent: FluentzColors.lightBlue,
                ),
              ],
            ),

            const SizedBox(height: 18),

            _sectionTitle("Mistakes breakdown"),
            ErrorsBreakdownCard(
              grammar: g,
              spelling: s,
              punctuation: p,
              wordChoice: w,
            ),

            const SizedBox(height: 16),

            _statTile(
              icon: Icons.refresh,
              title: "Retry sentences sent",
              value: "$retries",
              accent: Colors.grey.shade700,
            ),

            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: FluentzColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
                label: const Text(
                  "Back to chat",
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
