import 'package:flutter/material.dart';

import 'package:mobile/theme/fluentz_colors.dart';

import 'miniBar.dart';

class UserCompareBlock extends StatelessWidget {
  final String label;
  final dynamic block;
  const UserCompareBlock({Key? key, required this.label, required this.block}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final oldMap = (block is Map && block["old"] is Map) ? Map<String, dynamic>.from(block["old"]) : <String, dynamic>{};
    final newMap = (block is Map && block["new"] is Map) ? Map<String, dynamic>.from(block["new"]) : <String, dynamic>{};

    final writerOld = (oldMap["error_rate"] is num) ? (oldMap["error_rate"] as num).toDouble() : 0.0;
    final writerNew = (newMap["error_rate"] is num) ? (newMap["error_rate"] as num).toDouble() : 0.0;

    final coachOld = (oldMap["peer_fix_rate"] is num) ? (oldMap["peer_fix_rate"] as num).toDouble() : 0.0;
    final coachNew = (newMap["peer_fix_rate"] is num) ? (newMap["peer_fix_rate"] as num).toDouble() : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: FluentzColors.navy, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        MiniBar(label: "Writing (less is better)", oldV: writerOld, newV: writerNew, invert: true),
        const SizedBox(height: 8),
        MiniBar(label: "Coaching (more is better)", oldV: coachOld, newV: coachNew, invert: false),
      ],
    );
  }
}