import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/fluentz_colors.dart';

/// A chat bubble that can highlight mistakes (grammar/spelling)
/// and shows an educational bottom sheet on long press.
///
/// Works best when backend returns:
/// correction: {
///   "original": "...",
///   "corrected": "...",
///   "issues": [
///      {
///        "type": "grammar" | "spelling",
///        "start": 10,
///        "end": 18,
///        "wrong": "I goes",
///        "suggestion": "I go",
///        "explanation": "Use base verb with 'I'."
///      }
///   ],
///   "short_feedback": "It looks like you have a mistake..."
/// }
class MistakeChatBubble extends StatelessWidget {
  const MistakeChatBubble({
    super.key,
    required this.text,
    required this.isAi,
    this.correction,
    this.onUseCorrected,
    this.maxWidth = 330,
  });

  final String text;
  final bool isAi;

  /// correction payload from backend (optional)
  final Map<String, dynamic>? correction;

  /// Called when user taps "Use corrected"
  final void Function(String correctedText)? onUseCorrected;

  final double maxWidth;

  bool get _hasIssues {
    final c = correction;
    if (c == null) return false;
    final issues = c["issues"];
    return issues is List && issues.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final bg = isAi ? Colors.white.withOpacity(0.95) : FluentzColors.navy.withOpacity(0.92);
    final fg = isAi ? FluentzColors.navy : Colors.white;

    final bubble = Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      constraints: BoxConstraints(maxWidth: maxWidth),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.06)),
      ),
      child: isAi
          ? Text(
              text,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            )
          : _UserTextWithMistakes(
              text: text,
              correction: correction,
            ),
    );

    // Only long-press user messages with issues
    if (isAi || !_hasIssues) return bubble;

    return GestureDetector(
      onLongPress: () => _openMistakeSheet(context),
      child: bubble,
    );
  }

  void _openMistakeSheet(BuildContext context) {
    final c = correction ?? const <String, dynamic>{};
    final corrected = (c["corrected"] ?? "").toString().trim();
    final shortFeedback = (c["short_feedback"] ?? "It looks like you have a mistake.")
        .toString()
        .trim();

    final issuesRaw = c["issues"];
    final issues = (issuesRaw is List)
        ? issuesRaw.whereType<Map>().map((e) => e.map((k, v) => MapEntry(k.toString(), v))).toList()
        : <Map<String, dynamic>>[];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(.35),
      isScrollControlled: true,
      builder: (_) {
        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(.97),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              border: Border.all(color: Colors.white.withOpacity(.70)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.12),
                  blurRadius: 24,
                  offset: const Offset(0, -8),
                ),
              ],
            ),
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.55,
              minChildSize: 0.35,
              maxChildSize: 0.9,
              builder: (context, ctrl) {
                return ListView(
                  controller: ctrl,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        const Icon(Icons.auto_fix_high_rounded, color: FluentzColors.navy),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Correction",
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              color: FluentzColors.navy,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      shortFeedback,
                      style: TextStyle(
                        color: FluentzColors.navy.withOpacity(0.75),
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),

                    const SizedBox(height: 14),
                    _sectionTitle("Your sentence"),
                    _boxed(text),

                    const SizedBox(height: 12),
                    _sectionTitle("Correct sentence"),
                    _boxed(corrected.isEmpty ? "—" : corrected),

                    const SizedBox(height: 12),
                    _sectionTitle("What’s wrong?"),
                    if (issues.isEmpty)
                      _boxed("No details provided.")
                    else
                      ...issues.map((it) => _issueTile(it)).toList(),

                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _actionBtn(
                            label: "Copy corrected",
                            icon: Icons.copy_rounded,
                            onTap: corrected.isEmpty
                                ? null
                                : () async {
                                    await Clipboard.setData(ClipboardData(text: corrected));
                                    if (context.mounted) Navigator.pop(context);
                                  },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _actionBtn(
                            label: "Use corrected",
                            icon: Icons.check_rounded,
                            primary: true,
                            onTap: (corrected.isEmpty || onUseCorrected == null)
                                ? null
                                : () {
                                    onUseCorrected!(corrected);
                                    Navigator.pop(context);
                                  },
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        t,
        style: TextStyle(
          color: FluentzColors.navy.withOpacity(0.75),
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _boxed(String t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: FluentzColors.lightYellow.withOpacity(0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
      ),
      child: Text(
        t,
        style: const TextStyle(
          color: FluentzColors.navy,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
      ),
    );
  }

  Widget _issueTile(Map<String, dynamic> it) {
    final type = (it["type"] ?? "issue").toString();
    final wrong = (it["wrong"] ?? "").toString();
    final suggestion = (it["suggestion"] ?? "").toString();
    final explanation = (it["explanation"] ?? "").toString();

    final typeLabel = type == "spelling"
        ? "Spelling"
        : type == "grammar"
            ? "Grammar"
            : type;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.withOpacity(0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            typeLabel,
            style: TextStyle(
              color: Colors.red.shade700,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          if (wrong.isNotEmpty)
            Text("Wrong: $wrong", style: const TextStyle(fontWeight: FontWeight.w800)),
          if (suggestion.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text("Better: $suggestion", style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
          if (explanation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              explanation,
              style: TextStyle(
                color: FluentzColors.navy.withOpacity(0.75),
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _actionBtn({
    required String label,
    required IconData icon,
    bool primary = false,
    VoidCallback? onTap,
  }) {
    final bg = primary ? FluentzColors.navy : Colors.white;
    final fg = primary ? Colors.white : FluentzColors.navy;
    final bd = primary ? Colors.transparent : FluentzColors.navy.withOpacity(0.12);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: bd),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(fontWeight: FontWeight.w900, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders user text with highlighted mistake spans using (start,end).
class _UserTextWithMistakes extends StatelessWidget {
  const _UserTextWithMistakes({
    required this.text,
    required this.correction,
  });

  final String text;
  final Map<String, dynamic>? correction;

  @override
  Widget build(BuildContext context) {
    final issuesRaw = correction?["issues"];
    final issues = (issuesRaw is List)
        ? issuesRaw.whereType<Map>().map((e) => e.map((k, v) => MapEntry(k.toString(), v))).toList()
        : <Map<String, dynamic>>[];

    if (issues.isEmpty) {
      return Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
      );
    }

    // Extract spans safely
    final spans = _buildSpans(text, issues);

    return RichText(
      text: TextSpan(
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
        children: spans,
      ),
    );
  }

  List<TextSpan> _buildSpans(String t, List<Map<String, dynamic>> issues) {
    // Normalize and sort by start
    final items = <_SpanIssue>[];
    for (final it in issues) {
      final s = it["start"];
      final e = it["end"];
      final type = (it["type"] ?? "").toString();
      final start = (s is int) ? s : int.tryParse("$s");
      final end = (e is int) ? e : int.tryParse("$e");
      if (start == null || end == null) continue;
      if (start < 0 || end > t.length || start >= end) continue;
      items.add(_SpanIssue(start: start, end: end, type: type));
    }
    items.sort((a, b) => a.start.compareTo(b.start));

    // Merge overlaps by skipping overlapping segments (simple)
    final cleaned = <_SpanIssue>[];
    int lastEnd = -1;
    for (final it in items) {
      if (it.start < lastEnd) continue;
      cleaned.add(it);
      lastEnd = it.end;
    }

    final spans = <TextSpan>[];
    int idx = 0;

    for (final it in cleaned) {
      if (idx < it.start) {
        spans.add(TextSpan(text: t.substring(idx, it.start)));
      }

      final segment = t.substring(it.start, it.end);
      spans.add(
        TextSpan(
          text: segment,
          style: TextStyle(
            backgroundColor: Colors.red.withOpacity(0.22),
            decoration: TextDecoration.underline,
            decorationColor: Colors.red.withOpacity(0.95),
            decorationThickness: 2.0,
            // keep text white for your navy bubble
            color: Colors.white,
          ),
        ),
      );
      idx = it.end;
    }

    if (idx < t.length) spans.add(TextSpan(text: t.substring(idx)));

    return spans;
  }
}

class _SpanIssue {
  final int start;
  final int end;
  final String type;
  _SpanIssue({required this.start, required this.end, required this.type});
}