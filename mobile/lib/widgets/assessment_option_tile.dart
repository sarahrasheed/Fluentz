import 'package:flutter/material.dart';
import '../theme/fluentz_colors.dart';

class AssessmentOptionTile extends StatelessWidget {
  const AssessmentOptionTile({
    super.key,
    required this.text,
    required this.selected,
    required this.borderColor,
    this.fillColor,
    this.onTap,
  });

  final String text;
  final bool selected;
  final Color borderColor;
  final Color? fillColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = fillColor ??
        (selected ? FluentzColors.lightBlue.withOpacity(0.18) : Colors.white);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor,
            width: 1.2,
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: FluentzColors.navy,
            fontWeight: FontWeight.w800,
            height: 1.3,
          ),
        ),
      ),
    );
  }
}