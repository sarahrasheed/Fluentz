
import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';

class HowToUseCard extends StatelessWidget {
  final String receiverName;
  const HowToUseCard({Key? key, required this.receiverName}) : super(key: key);

  @override
  Widget build(BuildContext context) {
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
          const Text("How this teaches you both", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 10),
          Text(
            "1) You learn by writing with fewer mistakes.\n"
                "2) $receiverName learns by correcting your sentence.\n"
                "3) Next session: compare again to see improvement.",
            style: TextStyle(color: Colors.white.withOpacity(0.78), height: 1.35),
          ),
        ],
      ),
    );
  }
}