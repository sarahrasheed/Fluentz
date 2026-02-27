import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';

class CompareBarRow extends StatelessWidget {
  final String label;
  final double value;
  final double ratio;
  final Color accent;

  const CompareBarRow({
    super.key,
    required this.label,
    required this.value,
    required this.ratio,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final safeRatio = ratio.isNaN || ratio.isInfinite ? 0.0 : ratio.clamp(0.0, 1.0);

    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: FluentzColors.navy.withOpacity(0.75),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 12,
              color: FluentzColors.navy.withOpacity(0.08),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: safeRatio,
                child: Container(color: accent.withOpacity(0.85)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 44,
          child: Text(
            value.toStringAsFixed(value % 1 == 0 ? 0 : 1),
            textAlign: TextAlign.left,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}