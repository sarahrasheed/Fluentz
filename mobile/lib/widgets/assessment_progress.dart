import 'package:flutter/material.dart';

class AssessmentProgress extends StatelessWidget {
  const AssessmentProgress({
    super.key,
    required this.current,
    required this.total,
  });

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : (current / total).clamp(0.0, 1.0);

    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 10,
              backgroundColor: Colors.black.withOpacity(0.08),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          "$current/$total",
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}