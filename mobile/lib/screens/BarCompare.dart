import 'package:flutter/material.dart';
import 'CompareBarRow.dart';
import 'package:mobile/theme/fluentz_colors.dart';

class BarCompare extends StatelessWidget {
  final String leftLabel;
  final String rightLabel;
  final double leftValue;
  final double rightValue;
  final Color accent;

  const BarCompare({
    required this.leftLabel,
    required this.rightLabel,
    required this.leftValue,
    required this.rightValue,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final maxV = (leftValue > rightValue ? leftValue : rightValue);
    final denom = maxV <= 0 ? 1.0 : maxV;

    return Column(
      children: [
        CompareBarRow(label: leftLabel, value: leftValue, ratio: leftValue / denom, accent: accent),
        const SizedBox(height: 10),
        CompareBarRow(label: rightLabel, value: rightValue, ratio: rightValue / denom, accent: FluentzColors.hotYellow),
      ],
    );
  }
}