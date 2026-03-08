import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';

import 'MetricCompareCard.dart';
import 'StatChip.dart';

class ComparisonPanel extends StatelessWidget {
  final String title;
  final Map<String, dynamic> node; // backend payload
  final Color accent;

  const ComparisonPanel({
    super.key,
    required this.title,
    required this.node,
    required this.accent,
  });

  int _i(Map<String, dynamic> m, String k) =>
      int.tryParse((m[k] ?? 0).toString()) ?? 0;

  double _d(Map<String, dynamic> m, String k) =>
      double.tryParse((m[k] ?? 0).toString()) ?? 0.0;

  @override
  Widget build(BuildContext context) {
    final ok = node["ok"] == true;
    final reason = (node["reason"] ?? "").toString();

    final current = (node["current"] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    final hist = (node["history_avg"] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    final improved = (node["improved"] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};

    final sessions = int.tryParse((hist["sessions_count"] ?? 0).toString()) ?? 0;
    final mw = _i(current, "messages_written");

    // If comparison data failed to load
    if (!ok) {
      return _emptyState(context, reason.isNotEmpty ? reason : "Failed to load comparison");
    }

    // If there are no completed sessions to compare with
    if (sessions <= 0) {
      return _emptyState(context, "Not enough completed sessions for comparison yet");
    }

    final curGrammar = _i(current, "grammar_errors");
    final avgGrammar = _d(hist, "avg_grammar_errors");

    final curSpelling = _i(current, "spelling_errors");
    final avgSpelling = _d(hist, "avg_spelling_errors");

    final curPunct = _i(current, "punctuation_errors");
    final avgPunct = _d(hist, "avg_punctuation_errors");

    final curWord = _i(current, "word_choice_errors");
    final avgWord = _d(hist, "avg_word_choice_errors");

    bool imp(String k, int cur, double avg) {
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
                label: "$sessions historical sessions",
                color: FluentzColors.hotYellow,
              ),
              const SizedBox(width: 8),
              StatChip(
                icon: Icons.forum_rounded,
                label: "$mw messages today",
                color: FluentzColors.lightBlue,
              ),
            ],
          ),
          const SizedBox(height: 12),

          MetricCompareCard(
            title: "Grammar Errors",
            subtitle: "Today vs historical average (per session)",
            currentValue: curGrammar.toDouble(),
            avgValue: avgGrammar,
            accent: accent,
            improved: imp("grammar", curGrammar, avgGrammar),
          ),
          const SizedBox(height: 12),

          MetricCompareCard(
            title: "Spelling Errors",
            subtitle: "Today vs historical average (per session)",
            currentValue: curSpelling.toDouble(),
            avgValue: avgSpelling,
            accent: accent,
            improved: imp("spelling", curSpelling, avgSpelling),
          ),
          const SizedBox(height: 12),

          MetricCompareCard(
            title: "Punctuation Errors",
            subtitle: "Today vs historical average (per session)",
            currentValue: curPunct.toDouble(),
            avgValue: avgPunct,
            accent: accent,
            improved: imp("punctuation", curPunct, avgPunct),
          ),
          const SizedBox(height: 12),

          MetricCompareCard(
            title: "Word Choice Errors",
            subtitle: "Today vs historical average (per session)",
            currentValue: curWord.toDouble(),
            avgValue: avgWord,
            accent: accent,
            improved: imp("word_choice", curWord, avgWord),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context, String msg) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          msg,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: FluentzColors.navy.withOpacity(0.7),
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}