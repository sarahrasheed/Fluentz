import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'token_chip.dart';

class SentenceBuilder extends StatelessWidget {
  final List<String> tokens;
  final void Function(String token) onRemove;
  final VoidCallback onClear;

  const SentenceBuilder({
    super.key,
    required this.tokens,
    required this.onRemove,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: FluentzColors.navy.withOpacity(0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: FluentzColors.purple.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.edit_rounded,
                  color: FluentzColors.purple,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Your sentence',
                  style: TextStyle(
                    color: FluentzColors.navy,
                    fontWeight: FontWeight.w900,
                    fontSize: 15.5,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: tokens.isEmpty ? null : onClear,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Clear'),
                style: TextButton.styleFrom(
                  foregroundColor: FluentzColors.navy,
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 74),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: FluentzColors.lightYellow.withOpacity(0.42),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: FluentzColors.navy.withOpacity(0.07),
              ),
            ),
            child: tokens.isEmpty
                ? Center(
                    child: Text(
                      'Tap words below to build the sentence.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: FluentzColors.navy.withOpacity(0.58),
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  )
                : Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final t in tokens)
                        TokenChip(
                          text: t,
                          onTap: () => onRemove(t),
                          isSelected: true,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}