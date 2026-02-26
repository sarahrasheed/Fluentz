import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';


class FeedbackCard extends StatelessWidget {
  final Map<String, dynamic> feedback;

  const FeedbackCard({required this.feedback});

  @override
  Widget build(BuildContext context) {
    final title = (feedback["title"] ?? "Feedback").toString();
    final message = (feedback["message"] ?? "").toString();
    final improved = feedback["improved"];

    Color accent = FluentzColors.hotYellow;
    if (improved == true) accent = FluentzColors.lightBlue;
    if (improved == false) accent = FluentzColors.pink;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
        boxShadow: [
          BoxShadow(
            color: FluentzColors.navy.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.22),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.auto_awesome_rounded, color: FluentzColors.navy),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: FluentzColors.navy,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: FluentzColors.navy.withOpacity(0.75),
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}