import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'token_chip.dart';

class WordBank extends StatelessWidget {
  final List<String> tokens;
  final void Function(String token) onSelect;

  const WordBank({
    super.key,
    required this.tokens,
    required this.onSelect,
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
                  color: FluentzColors.lightBlue.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.view_module_rounded,
                  color: FluentzColors.lightBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Word bank',
                  style: TextStyle(
                    color: FluentzColors.navy,
                    fontWeight: FontWeight.w900,
                    fontSize: 15.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: FluentzColors.hotYellow.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${tokens.length} words',
                  style: const TextStyle(
                    color: FluentzColors.navy,
                    fontWeight: FontWeight.w900,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (tokens.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
              decoration: BoxDecoration(
                color: FluentzColors.lightYellow.withOpacity(0.42),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: FluentzColors.navy.withOpacity(0.07),
                ),
              ),
              child: Text(
                'No more words left.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: FluentzColors.navy.withOpacity(0.58),
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final t in tokens)
                  TokenChip(
                    text: t,
                    onTap: () => onSelect(t),
                    isSelected: false,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}