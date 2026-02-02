import 'package:flutter/material.dart';
import 'MetricCompareCard.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'StatChip.dart';
class ComparisonPanel extends StatelessWidget {
  final String title;
  final Map<String, dynamic> node; // backend payload
  final Color accent;

  const ComparisonPanel({
    required this.title,
    required this.node,
    required this.accent,
  });

  int _i(Map<String, dynamic> m, String k) => int.tryParse((m[k] ?? 0).toString()) ?? 0;
  double _d(Map<String, dynamic> m, String k) => double.tryParse((m[k] ?? 0).toString()) ?? 0.0;

  @override
  Widget build(BuildContext context) {
    final current = (node["current"] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    final hist = (node["history_avg"] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    final improved = (node["improved"] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};

    final sessions = int.tryParse((hist["sessions_count"] ?? hist["sessions_count"] ?? 0).toString()) ?? 0;
    final mw = _i(current, "messages_written");

    final curGrammar = _i(current, "grammar_errors");
    final avgGrammar = _d(hist, "avg_grammar_errors");

    final curSpelling = _i(current, "spelling_errors");
    final avgSpelling = _d(hist, "avg_spelling_errors");

    final curPunct = _i(current, "punctuation_errors");
    final avgPunct = _d(hist, "avg_punctuation_errors");

    final curWord = _i(current, "word_choice_errors");
    final avgWord = _d(hist, "avg_word_choice_errors");

    bool _imp(String k, int cur, double avg) {
      if (sessions <= 0) return false;
      if (improved.containsKey(k)) return improved[k] == true;
      return cur.toDouble() < avg;
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),

          Row(
            children: [
              StatChip(
                icon: Icons.history_rounded,
                label: "$sessions سيشنات تاريخية",
                color: FluentzColors.hotYellow,
              ),
              const SizedBox(width: 8),
              StatChip(
                icon: Icons.forum_rounded,
                label: "$mw رسائل اليوم",
                color: FluentzColors.lightBlue,
              ),
            ],
          ),
          const SizedBox(height: 12),

          MetricCompareCard(
            title: "أخطاء Grammar",
            subtitle: "اليوم vs متوسط السابق (لكل سيشن)",
            currentValue: curGrammar.toDouble(),
            avgValue: avgGrammar,
            accent: accent,
            improved: _imp("grammar", curGrammar, avgGrammar),
          ),
          const SizedBox(height: 12),

          MetricCompareCard(
            title: "أخطاء Spelling",
            subtitle: "اليوم vs متوسط السابق (لكل سيشن)",
            currentValue: curSpelling.toDouble(),
            avgValue: avgSpelling,
            accent: accent,
            improved: _imp("spelling", curSpelling, avgSpelling),
          ),
          const SizedBox(height: 12),

          MetricCompareCard(
            title: "أخطاء Punctuation",
            subtitle: "اليوم vs متوسط السابق (لكل سيشن)",
            currentValue: curPunct.toDouble(),
            avgValue: avgPunct,
            accent: accent,
            improved: _imp("punctuation", curPunct, avgPunct),
          ),
          const SizedBox(height: 12),

          MetricCompareCard(
            title: "Word choice",
            subtitle: "اليوم vs متوسط السابق (لكل سيشن)",
            currentValue: curWord.toDouble(),
            avgValue: avgWord,
            accent: accent,
            improved: _imp("word_choice", curWord, avgWord),
          ),
        ],
      ),
    );
  }
}