import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';

class AttemptsIndicator extends StatelessWidget {
  final int attemptNo;
  final int maxAttempts;

  const AttemptsIndicator({
    super.key,
    required this.attemptNo,
    required this.maxAttempts,
  });

  @override
  Widget build(BuildContext context) {
    final used = (attemptNo - 1).clamp(0, maxAttempts);
    final left = (maxAttempts - used).clamp(0, maxAttempts);

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: FluentzColors.purple.withOpacity(0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.autorenew_rounded,
            size: 18,
            color: FluentzColors.purple,
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'Attempts',
          style: TextStyle(
            color: FluentzColors.navy,
            fontWeight: FontWeight.w900,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(width: 10),
        Row(
          children: List.generate(maxAttempts, (i) {
            final filled = i < used;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 11,
              height: 11,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled
                    ? FluentzColors.navy
                    : FluentzColors.navy.withOpacity(0.14),
              ),
            );
          }),
        ),
        const SizedBox(width: 4),
        Text(
          '$left/$maxAttempts',
          style: TextStyle(
            color: FluentzColors.navy.withOpacity(0.65),
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
          ),
        ),
      ],
    );
  }
}