import 'dart:math' as math;
import 'ErrItem.dart';
import 'package:flutter/material.dart';

class DonutPainter extends CustomPainter {
  final List<ErrItem> items;
  final int total;

  DonutPainter({required this.items, required this.total});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    // ✅ stroke أوضح شوي
    final stroke = radius * 0.24;

    // ✅ خلفية الدونات لازم تكون غامقة خفيف عشان تبين على الأبيض
    final bgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = Colors.black.withOpacity(0.08)
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius - stroke / 2, bgPaint);

    if (total <= 0) return;

    double start = -math.pi / 2;
    for (final it in items) {
      if (it.count <= 0) continue;

      final sweep = (it.count / total) * (2 * math.pi);

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = it.color // ✅ بدون opacity عشان يطلع قوي وواضح
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - stroke / 2),
        start,
        sweep,
        false,
        paint,
      );

      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant DonutPainter oldDelegate) {
    return oldDelegate.total != total || oldDelegate.items != items;
  }
}
