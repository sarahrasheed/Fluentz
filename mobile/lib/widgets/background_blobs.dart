import 'package:flutter/material.dart';
import '../theme/fluentz_colors.dart';

class BackgroundBlobs extends StatelessWidget {
  const BackgroundBlobs({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -120,
          left: -90,
          child: _blob(FluentzColors.hotYellow.withOpacity(0.35), 240),
        ),
        Positioned(
          bottom: -140,
          right: -90,
          child: _blob(FluentzColors.lightBlue.withOpacity(0.25), 280),
        ),
        Positioned(
          top: 140,
          right: -110,
          child: _blob(FluentzColors.pink.withOpacity(0.18), 220),
        ),
      ],
    );
  }

  Widget _blob(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.25),
            blurRadius: 90,
            spreadRadius: 10,
          ),
        ],
      ),
    );
  }
}