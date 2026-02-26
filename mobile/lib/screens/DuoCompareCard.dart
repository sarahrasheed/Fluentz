
import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'UserCompareBlock.dart';

class _DuoCompareCard extends StatelessWidget {
  final String receiverName;
  final Map<String, dynamic>? pairComparison;

  const _DuoCompareCard({Key? key, required this.receiverName, required this.pairComparison}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final found = pairComparison?["found"] == true;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.group_outlined, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Duo Progress (you + $receiverName)",
                  style: const TextStyle(color: FluentzColors.navy, fontSize: 15.5, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (!found)
            Text(
              "Press Compare to see your last two sessions together.",
              style: TextStyle(color: Colors.white.withOpacity(0.75)),
            )
          else ...[
            const SizedBox(height: 6),
            UserCompareBlock(label: "You", block: pairComparison?["a"]),
            const SizedBox(height: 10),
            UserCompareBlock(label: receiverName, block: pairComparison?["b"]),
          ],
        ],
      ),
    );
  }
}