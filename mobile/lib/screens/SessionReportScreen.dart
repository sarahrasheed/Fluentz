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

  String _shortId(String id) {
    if (id.length <= 12) return id;
    return "${id.substring(0, 12)}…";
  }

  @override
  Widget build(BuildContext context) {
    final bg = FluentzColors.lightYellow; // خليها، بس رح نخلي النص غامق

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

    // --- UI Helpers ---
    Widget chip(String text, {IconData? icon}) => Container(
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

    Widget statTile({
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

    Widget sectionTitle(String t) => Padding(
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
                      chip("Session: ${_shortId(sessionId)}", icon: Icons.tag),
                      chip("Messages: $messagesSent", icon: Icons.message_outlined),
                      chip("Errors: $total", icon: Icons.rule),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Top Stats
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.15,
              children: [
                statTile(
                  icon: Icons.message_outlined,
                  title: "Messages sent",
                  value: "$messagesSent",
                  accent: FluentzColors.navy,
                ),
                statTile(
                  icon: Icons.lightbulb_outline,
                  title: "Hints used",
                  value: "$hints",
                  accent: FluentzColors.hotYellow,
                ),
                statTile(
                  icon: Icons.auto_fix_high,
                  title: "Fix tries (you)",
                  value: "$senderFix",
                  accent: FluentzColors.purple,
                ),
                statTile(
                  icon: Icons.school_outlined,
                  title: "Fix tries (partner)",
                  value: "$receiverFix",
                  accent: FluentzColors.lightBlue,
                ),
              ],
            ),

            const SizedBox(height: 18),

            sectionTitle("Mistakes breakdown"),

            // خلي ErrorsBreakdownCard كمان تكون ألوانها غامقة/واضحة
            ErrorsBreakdownCard(
              grammar: g,
              spelling: s,
              punctuation: p,
              wordChoice: w,
            ),

            const SizedBox(height: 16),

            statTile(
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
