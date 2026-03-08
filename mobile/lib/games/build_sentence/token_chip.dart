import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';

class TokenChip extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final bool isSelected;

  const TokenChip({
    super.key,
    required this.text,
    required this.onTap,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isSelected
        ? FluentzColors.accent.withOpacity(0.12)
        : Colors.white;

    final border = isSelected
        ? FluentzColors.accent.withOpacity(0.30)
        : FluentzColors.navy.withOpacity(0.08);

    final textColor = isSelected
        ? FluentzColors.navy
        : FluentzColors.textPrimary;

    final iconBg = isSelected
        ? FluentzColors.accent
        : FluentzColors.lightBlue.withOpacity(0.16);

    final iconColor = isSelected
        ? Colors.white
        : FluentzColors.lightBlue;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isSelected ? Icons.close_rounded : Icons.add_rounded,
                  size: 14,
                  color: iconColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}