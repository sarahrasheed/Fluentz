import 'package:flutter/material.dart';

import 'package:mobile/theme/fluentz_colors.dart';
class MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const MiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: FluentzColors.lightYellow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: FluentzColors.navy.withOpacity(0.65),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}