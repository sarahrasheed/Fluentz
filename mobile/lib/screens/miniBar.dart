
import 'package:flutter/material.dart';

import 'package:mobile/theme/fluentz_colors.dart';

class MiniBar extends StatelessWidget {
  final String label;
  final double oldV;
  final double newV;
  final bool invert;

  const MiniBar({Key? key, required this.label, required this.oldV, required this.newV, required this.invert}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final oldP = (oldV * 100).clamp(0, 100).toDouble();
    final newP = (newV * 100).clamp(0, 100).toDouble();

    final improved = invert ? (newV < oldV) : (newV > oldV);
    final arrow = improved ? "↑" : "↓";

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: FluentzColors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: TextStyle(color: Colors.white.withOpacity(0.80), fontWeight: FontWeight.w700, fontSize: 12.5)),
              ),
              Text("$arrow ${newP.toStringAsFixed(0)}%", style: const TextStyle(color: FluentzColors.navy, fontWeight: FontWeight.w900)),
              const SizedBox(width: 6),
              Text("(was ${oldP.toStringAsFixed(0)}%)", style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 12)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (newP / 100.0),
              minHeight: 8,
              backgroundColor: Colors.white.withOpacity(0.14),
              valueColor: AlwaysStoppedAnimation<Color>(improved ?  FluentzColors.purple :  FluentzColors.hotYellow),
            ),
          ),
        ],
      ),
    );
  }
}