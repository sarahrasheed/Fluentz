import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'MiniMetricRow.dart';

class _FeedbackHeroCard extends StatelessWidget {
  final String receiverName;
  final Map<String, dynamic>? sessionFeedback;

  const _FeedbackHeroCard({Key? key, required this.receiverName, required this.sessionFeedback}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final title = (sessionFeedback?["title"] ?? "Session summary").toString();
    final text = (sessionFeedback?["text"] ?? "Finish a session to see feedback here.").toString();
    final improved = sessionFeedback?["improved"];

    IconData icon;
    String badge;
    if (improved == true) {
      icon = Icons.emoji_events_outlined;
      badge = "Great job";
    } else if (improved == false) {
      icon = Icons.tips_and_updates_outlined;
      badge = "Keep going";
    } else {
      icon = Icons.auto_awesome_outlined;
      badge = "Start";
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: FluentzColors.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: FluentzColors.navy, fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(color: FluentzColors.navy, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            text,
            style: TextStyle(color: FluentzColors.textPrimary.withOpacity(0.88), height: 1.35, fontSize: 13.5),
          ),
          const SizedBox(height: 14),
          MiniMetricRow(sessionFeedback: sessionFeedback),
          const SizedBox(height: 6),
          Text(
            "Tip: Try fixing your friend's sentence first — then write your own clean sentence.",
            style: TextStyle(color: Colors.white.withOpacity(0.62), fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}