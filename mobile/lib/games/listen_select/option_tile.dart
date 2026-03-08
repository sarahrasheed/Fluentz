import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';

class OptionTile extends StatelessWidget {
  final String text;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  const OptionTile({
    super.key,
    required this.text,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color borderColor = selected
        ? FluentzColors.accent
        : FluentzColors.navy.withOpacity(0.08);

    final Color backgroundColor = selected
        ? FluentzColors.accent.withOpacity(0.08)
        : Colors.white;

    final Color iconBg = selected
        ? FluentzColors.accent
        : FluentzColors.surfaceAlt;

    final Color iconColor = selected
        ? Colors.white
        : FluentzColors.textSecondary;

    final Color textColor = disabled
        ? FluentzColors.textSecondary.withOpacity(0.75)
        : FluentzColors.textPrimary;

    return Opacity(
      opacity: disabled ? 0.72 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: borderColor,
                width: selected ? 1.8 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: selected
                      ? FluentzColors.accent.withOpacity(0.14)
                      : Colors.black.withOpacity(0.04),
                  blurRadius: selected ? 18 : 14,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: iconBg,
                    border: Border.all(
                      color: selected
                          ? FluentzColors.accent
                          : FluentzColors.navy.withOpacity(0.10),
                    ),
                  ),
                  child: Icon(
                    selected
                        ? Icons.check_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: iconColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}