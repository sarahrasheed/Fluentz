import 'package:flutter/material.dart';

class LegendRow extends StatelessWidget {
  final String label;
  final int count;
  final double percent;
  final Color color;

  const LegendRow({
    super.key,
    required this.label,
    required this.count,
    required this.percent,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor = Colors.black.withOpacity(0.82);
    final subColor = Colors.black.withOpacity(0.62);
    final borderColor = Colors.black.withOpacity(0.06);

    return Row(
      children: [
        // color dot
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        const SizedBox(width: 8),

        // label + count
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: titleColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                "$count",
                style: TextStyle(
                  color: subColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),

        // percent pill (واضحة)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.04),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderColor),
          ),
          child: Text(
            "${percent.isNaN ? 0 : percent.round()}%",
            style: TextStyle(
              color: titleColor,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}
