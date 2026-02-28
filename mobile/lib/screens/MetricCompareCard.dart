import 'package:flutter/material.dart';
import 'MiniStat.dart';
import 'BarCompare.dart';

import 'package:mobile/theme/fluentz_colors.dart';


class MetricCompareCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final double currentValue;
  final double avgValue;
  final Color accent;
  final bool improved;

  const MetricCompareCard({
    required this.title,
    required this.subtitle,
    required this.currentValue,
    required this.avgValue,
    required this.accent,
    required this.improved,
  });

  @override
  Widget build(BuildContext context) {
    final delta = avgValue - currentValue;
    final betterText = improved ? "تحسّن ✅" : "بدها شغل 💡";

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
        boxShadow: [
          BoxShadow(
            color: FluentzColors.navy.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: FluentzColors.navy,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: (improved ? FluentzColors.lightBlue : FluentzColors.pink).withOpacity(0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  betterText,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: FluentzColors.navy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: FluentzColors.navy.withOpacity(0.65),
              height: 1.2,
            ),
          ),
          const SizedBox(height: 14),

          BarCompare(
            leftLabel: "اليوم",
            rightLabel: "المتوسط",
            leftValue: currentValue,
            rightValue: avgValue,
            accent: accent,
          ),
          const SizedBox(height: 10),

          Row(
            children: [
              MiniStat(label: "اليوم", value: currentValue.toStringAsFixed(0)),
              const SizedBox(width: 10),
              MiniStat(label: "المتوسط", value: avgValue.toStringAsFixed(1)),
              const Spacer(),
              Text(
                "فرق: ${delta >= 0 ? "+" : ""}${delta.toStringAsFixed(1)}",
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: FluentzColors.navy.withOpacity(0.75),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}