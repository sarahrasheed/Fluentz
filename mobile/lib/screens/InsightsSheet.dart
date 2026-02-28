import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'PrimaryPillButton.dart';
import 'FeedbackCard.dart';
import 'EmptyStateCard.dart';
import 'ComparisonPanel.dart';
class InsightsSheet extends StatelessWidget {
  final String myUserId;
  final String receiverName;
  final Future<void> Function() onCompare;
  final Map<String, dynamic>? sessionFeedback;
  final Map<String, dynamic>? pairComparison;

  const InsightsSheet({
    Key? key,
    required this.myUserId,
    required this.receiverName,
    required this.onCompare,
    required this.sessionFeedback,
    required this.pairComparison,
  }) : super(key: key);

  Map<String, dynamic> _asMap(dynamic v) => (v is Map) ? v.cast<String, dynamic>() : <String, dynamic>{};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final pc = pairComparison;
    final bool hasPair = pc != null && (pc["ok"] == true);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: const BoxDecoration(
          color: FluentzColors.lightYellow,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle
                Container(
                  width: 52,
                  height: 5,
                  decoration: BoxDecoration(
                    color: FluentzColors.navy.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "تقدّمك مع $receiverName",
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: FluentzColors.navy,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    PrimaryPillButton(
                      label: "قارن",
                      icon: Icons.insights_rounded,
                      onTap: () async {
                        await onCompare();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (sessionFeedback != null) ...[
                  FeedbackCard(feedback: _asMap(sessionFeedback)),
                  const SizedBox(height: 12),
                ],

                if (!hasPair) ...[
                  EmptyStateCard(
                    title: "ما في مقارنة جاهزة",
                    subtitle: "اضغط (قارن) عشان نحسب مقارنة اليوم مع كل محادثاتكم السابقة.",
                    icon: Icons.query_stats_rounded,
                  ),
                  const SizedBox(height: 10),
                ] else ...[
                  SizedBox(
                    height: 520,
                    child: ComparisonPanel(
                      title: "مقارنة اليوم مع تاريخك",
                      node: _asMap(pc),
                      accent: FluentzColors.purple,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}