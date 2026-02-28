import 'package:flutter/material.dart';
import '../theme/fluentz_colors.dart';

class BackgroundBlobs extends StatelessWidget {
  const BackgroundBlobs({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -80,
          right: -90,
          child: _Blob(size: 220, color: FluentzColors.purple.withOpacity(0.20)),
        ),
        Positioned(
          top: 140,
          left: -110,
          child: _Blob(size: 240, color: FluentzColors.lightBlue.withOpacity(0.18)),
        ),
        Positioned(
          bottom: -110,
          right: -120,
          child: _Blob(size: 280, color: FluentzColors.pink.withOpacity(0.14)),
        ),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  final double size;
  final Color color;
  const _Blob({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}