import 'package:flutter/material.dart';
import 'ErrItem.dart';
import 'DonutPainter.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'LegendRow.dart';
import 'BarRow.dart';

class ErrorsBreakdownCard extends StatelessWidget {
  final int grammar;
  final int spelling;
  final int punctuation;
  final int wordChoice;

  const ErrorsBreakdownCard({
    super.key,
    required this.grammar,
    required this.spelling,
    required this.punctuation,
    required this.wordChoice,
  });

  @override
  Widget build(BuildContext context) {
    final total = (grammar + spelling + punctuation + wordChoice);

    // ✅ ألوان ثابتة واضحة (بدل Theme.colorScheme اللي ممكن يعطيك ألوان مش مناسبة)
    final items = <ErrItem>[
      ErrItem('Grammar', grammar, FluentzColors.purple),
      ErrItem('Spelling', spelling, FluentzColors.hotYellow),
      ErrItem('Punctuation', punctuation, FluentzColors.navy),
      ErrItem('Word choice', wordChoice, FluentzColors.lightBlue),
    ];

    final titleColor = Colors.black.withOpacity(0.86);
    final subColor = Colors.black.withOpacity(0.65);
    final borderColor = Colors.black.withOpacity(0.06);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white, // ✅ واضح
        border: Border.all(color: borderColor),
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
          // Header
          Row(
            children: [
              Icon(Icons.analytics_outlined, color: FluentzColors.navy.withOpacity(0.85), size: 18),
              const SizedBox(width: 8),
              Text(
                'Mistakes breakdown',
                style: TextStyle(
                  color: titleColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: borderColor),
                ),
                child: Text(
                  'Total: $total',
                  style: TextStyle(
                    color: subColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Empty state
          if (total == 0)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: FluentzColors.lightBlue.withOpacity(0.10),
                border: Border.all(color: FluentzColors.lightBlue.withOpacity(0.25)),
              ),
              child: Text(
                'No mistakes in this session 🎉',
                style: TextStyle(
                  color: Colors.black.withOpacity(0.78),
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  height: 120,
                  child: CustomPaint(
                    painter: DonutPainter(items: items, total: total),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$total',
                            style: TextStyle(
                              color: titleColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 22,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'mistakes',
                            style: TextStyle(
                              color: subColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: items.map((it) {
                      final pct = (it.count / total) * 100.0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LegendRow(
                          label: it.label,
                          count: it.count,
                          percent: pct,
                          color: it.color,
                          // ✅ لو LegendRow عندك ما فيه textColor، تجاهل هالسطر
                          // textColor: titleColor,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),

          const SizedBox(height: 12),
          Container(height: 1, color: Colors.black.withOpacity(0.06)),
          const SizedBox(height: 12),

          // Bars
          Column(
            children: items.map((it) {
              final frac = total == 0 ? 0.0 : (it.count / total).clamp(0.0, 1.0);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: BarRow(
                  label: it.label,
                  count: it.count,
                  fraction: frac,
                  color: it.color,
                  // ✅ إذا BarRow عندك يدعم textColor، مرره:
                  // textColor: titleColor,
                  // subTextColor: subColor,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
