import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'MetricChip.dart';
class MiniMetricRow extends StatelessWidget {
  final Map<String, dynamic>? sessionFeedback;
  const MiniMetricRow({Key? key, required this.sessionFeedback}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final cur = (sessionFeedback?["current"] is Map) ? Map<String, dynamic>.from(sessionFeedback!["current"]) : <String, dynamic>{};
    final prev = (sessionFeedback?["previous"] is Map) ? Map<String, dynamic>.from(sessionFeedback!["previous"]) : null;

    final curErr = (cur["errors"] ?? 0).toString();
    final curRate = _fmtPercent(cur["error_rate"]);
    final peerRate = _fmtPercent(cur["peer_fix_rate"]);

    final prevRate = prev == null ? null : _fmtPercent(prev["error_rate"]);
    final delta = (prev == null) ? null : _deltaArrow(cur["error_rate"], prev["error_rate"]);

    return Row(
      children: [
        MetricChip(label: "Your errors", value: curErr),
        const SizedBox(width: 8),
        MetricChip(label: "Error rate", value: delta == null ? curRate : "$delta $curRate (was $prevRate)"),
        const SizedBox(width: 8),
        MetricChip(label: "Coach rate", value: peerRate),
      ],
    );
  }

  static String _fmtPercent(dynamic v) {
    final d = (v is num) ? v.toDouble() : 0.0;
    final p = (d * 100.0);
    return "${p.toStringAsFixed(0)}%";
  }

  static String _deltaArrow(dynamic now, dynamic old) {
    final n = (now is num) ? now.toDouble() : 0.0;
    final o = (old is num) ? old.toDouble() : 0.0;
    if (n < o) return "↓";
    if (n > o) return "↑";
    return "→";
  }
}