import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';


class NoteCard extends StatelessWidget {
  final IconData icon;
  final String text;

  const NoteCard({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: FluentzColors.lightYellow,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: FluentzColors.navy),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: FluentzColors.navy.withOpacity(0.80),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}