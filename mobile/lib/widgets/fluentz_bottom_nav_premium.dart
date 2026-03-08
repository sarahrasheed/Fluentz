import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/fluentz_colors.dart';
import 'package:material_symbols_icons/symbols.dart';

class FluentzBottomNavPremium extends StatelessWidget {
  const FluentzBottomNavPremium({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final items = const [
      _NavItem(label: "Home", icon: Symbols.home_rounded),
      _NavItem(label: "Chats", icon: Symbols.forum_rounded),
      _NavItem(label: "Scenarios", icon: Symbols.chat_bubble_rounded),
      _NavItem(label: "Challenges", icon: Symbols.calendar_month_rounded),
      _NavItem(label: "Games", icon: Symbols.sports_esports_rounded),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 74,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.78),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Colors.white.withOpacity(.55)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(.10),
                    blurRadius: 26,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // Animated pill indicator under selected item
                  LayoutBuilder(
                    builder: (context, c) {
                      final w = c.maxWidth / items.length;
                      return AnimatedPositioned(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        left: w * currentIndex + (w * 0.12),
                        top: 10,
                        child: Container(
                          width: w * 0.76,
                          height: 54,
                          decoration: BoxDecoration(
                            color: FluentzColors.info.withOpacity(.12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      );
                    },
                  ),

                  Row(
                    children: List.generate(items.length, (i) {
                      final it = items[i];
                      final selected = i == currentIndex;

                      return Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(26),
                          onTap: () => onTap(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOut,
                            padding: const EdgeInsets.only(top: 10),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  it.icon,
                                  // fill=1 when selected, outline when not
                                  fill: selected ? 1 : 0,
                                  size: 26,
                                  color: selected
                                      ? FluentzColors.navy
                                      : FluentzColors.navy.withOpacity(.45),
                                ),
                                const SizedBox(height: 4),
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 180),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight:
                                        selected ? FontWeight.w900 : FontWeight.w700,
                                    color: selected
                                        ? FluentzColors.navy
                                        : FluentzColors.navy.withOpacity(.45),
                                  ),
                                  child: Text(it.label),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  const _NavItem({required this.label, required this.icon});
}