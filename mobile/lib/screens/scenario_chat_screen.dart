import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';

import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';
import '../widgets/auth_feedback.dart';

class ScenarioChatScreen extends StatefulWidget {
  const ScenarioChatScreen({
    super.key,
    required this.scenarioId,
    required this.scenarioTitle,
    required this.description,
    required this.userRole,
    required this.aiRole,
    required this.keywords,
    this.setting = "",
    this.userId = 1,
  });

  final String scenarioId;
  final String scenarioTitle;
  final String description;
  final String userRole;
  final String aiRole;
  final List<String> keywords;

  final String setting;
  final int userId;

  @override
  State<ScenarioChatScreen> createState() => _ScenarioChatScreenState();
}

class _ScenarioChatScreenState extends State<ScenarioChatScreen> {
  static const int _backendPort = 8000;

  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();

  bool _starting = true;
  bool _sending = false;

  String? _sessionId;
  final List<_Msg> _messages = [];

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _ttsEnabled = true;

  String _baseUrl() {
    if (kIsWeb) return "http://127.0.0.1:$_backendPort";
    return "http://10.0.2.2:$_backendPort";
  }

  @override
  void initState() {
    super.initState();
    _startScenario();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _scrollToBottom() async {
    await Future.delayed(const Duration(milliseconds: 30));
    if (!mounted || !_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent + 90,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  Future<void> _startScenario() async {
    setState(() => _starting = true);

    try {
      final url = Uri.parse("${_baseUrl()}/scenario/start");
      final res = await http.post(
        url,
        headers: const {"Content-Type": "application/json"},
        body: jsonEncode({
          "user_id": widget.userId,
          "scenario_id": widget.scenarioId,
          "title": widget.scenarioTitle,
          "setting":
              widget.setting.isNotEmpty ? widget.setting : "Unknown setting",
          "description": widget.description,
          "user_role": widget.userRole,
          "ai_role": widget.aiRole,
          "keywords": widget.keywords,
        }),
      );

      if (!mounted) return;

      if (res.statusCode != 200) {
        showAuthError(context, "Failed to start scenario: ${res.body}");
        setState(() => _starting = false);
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      _sessionId = data["session_id"]?.toString();

      setState(() {
        _messages.clear();
        _starting = false;
      });

      _appendReplies(data);
      await _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() => _starting = false);
      showAuthError(
          context, "Cannot reach server. Make sure backend is running.");
    }
  }

  void _appendReplies(Map<String, dynamic> data) async {
    final replies = data["replies"];
    if (replies is! List) return;

    for (final r in replies) {
      if (r is! Map) continue;

      final fromAi = (r["from_ai"] ?? true) == true;
      final kind = (r["kind"] ?? (fromAi ? "chat" : "user")).toString();
      final text = (r["text"] ?? "").toString();
      final audioB64 = (r["audio_base64"] ?? "").toString();

      final highlightsRaw = r["highlights"];
      final highlights = <_Highlight>[];
      if (highlightsRaw is List) {
        for (final h in highlightsRaw) {
          if (h is Map) {
            final s = int.tryParse("${h["start"]}") ?? -1;
            final e = int.tryParse("${h["end"]}") ?? -1;
            final suggest = (h["suggest"] ?? "").toString();
            if (s >= 0 && e > s && e <= text.length) {
              highlights.add(_Highlight(start: s, end: e, suggest: suggest));
            }
          }
        }
      }

      if (text.trim().isEmpty) continue;

      setState(() {
        _messages.add(_Msg(
          localId: DateTime.now().microsecondsSinceEpoch.toString(),
          fromAi: fromAi,
          kind: kind,
          text: text,
          highlights: highlights,
        ));
      });

      if (audioB64.trim().isNotEmpty) {
        await _playAudioBase64(audioB64);
      }
    }
  }

  void _appendRepliesWithLocalUserUpdate(
    Map<String, dynamic> data, {
    required String localUserId,
  }) async {
    final replies = data["replies"];
    if (replies is! List) return;

    for (final r in replies) {
      if (r is! Map) continue;

      final fromAi = (r["from_ai"] ?? true) == true;
      final kind = (r["kind"] ?? (fromAi ? "chat" : "user")).toString();
      final text = (r["text"] ?? "").toString();
      final audioB64 = (r["audio_base64"] ?? "").toString();

      // parse highlights
      final highlightsRaw = r["highlights"];
      final highlights = <_Highlight>[];
      if (highlightsRaw is List) {
        for (final h in highlightsRaw) {
          if (h is Map) {
            final s = int.tryParse("${h["start"]}") ?? -1;
            final e = int.tryParse("${h["end"]}") ?? -1;
            final suggest = (h["suggest"] ?? "").toString();
            if (s >= 0 && e > s && e <= text.length) {
              highlights.add(_Highlight(start: s, end: e, suggest: suggest));
            }
          }
        }
      }

      // ✅ If backend echoes the user message, DON'T add a second bubble.
      // Instead: update the already-shown user bubble (same localUserId) with highlights.
      if (!fromAi && (kind == "user")) {
        final idx = _messages.lastIndexWhere((m) => m.localId == localUserId);
        if (idx != -1) {
          setState(() {
            _messages[idx] = _messages[idx].copyWith(
              highlights: highlights,
            );
          });
        }
        continue;
      }

      // normal AI replies
      if (text.trim().isEmpty) continue;

      setState(() {
        _messages.add(_Msg(
          localId: DateTime.now().microsecondsSinceEpoch.toString(),
          fromAi: fromAi,
          kind: kind,
          text: text,
          highlights: const [],
        ));
      });

      if (audioB64.trim().isNotEmpty) {
        await _playAudioBase64(audioB64);
      }
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending || _starting) return;

    if (_sessionId == null) {
      showAuthError(context, "Scenario session is not ready yet.");
      return;
    }

    // ✅ create a local id for this outgoing user message
    final localId = DateTime.now().microsecondsSinceEpoch.toString();

    setState(() {
      _sending = true;

      // ✅ show user message immediately (no highlights yet)
      _messages.add(_Msg(
        localId: localId,
        fromAi: false,
        kind: "user",
        text: text,
        highlights: const [],
      ));

      _controller.clear();
    });

    await _scrollToBottom();

    try {
      final url = Uri.parse("${_baseUrl()}/scenario/message");
      final res = await http.post(
        url,
        headers: const {"Content-Type": "application/json"},
        body: jsonEncode({
          "session_id": _sessionId,
          "message": text,
        }),
      );

      if (!mounted) return;

      if (res.statusCode != 200) {
        showAuthError(context, "Failed to send message: ${res.body}");
        setState(() => _sending = false);
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      setState(() => _sending = false);

      // ✅ apply the response: update the just-sent user message with highlights, and add AI replies
      _appendRepliesWithLocalUserUpdate(data, localUserId: localId);

      await _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      showAuthError(context, "Network error. Could not send message.");
    }
  }

  Future<void> _playAudioBase64(String b64) async {
    if (!_ttsEnabled) return;
    final s = b64.trim();
    if (s.isEmpty) return;

    try {
      final Uint8List bytes = base64Decode(s);

      await _audioPlayer.stop();
      await _audioPlayer.setVolume(1.0); // max app volume
      await _audioPlayer.play(BytesSource(bytes));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      appBar: AppBar(
        backgroundColor: FluentzColors.lightYellow,
        elevation: 0,
        foregroundColor: FluentzColors.navy,
        title: Text(widget.scenarioTitle,
            style: const TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
            tooltip: _ttsEnabled ? "Mute voice" : "Unmute voice",
            icon: Icon(_ttsEnabled ? Icons.volume_up : Icons.volume_off),
            onPressed: () async {
              setState(() => _ttsEnabled = !_ttsEnabled);
              if (!_ttsEnabled) await _audioPlayer.stop();
            },
          ),
          IconButton(
            onPressed: _starting ? null : _startScenario,
            icon: const Icon(Icons.refresh),
            tooltip: "Restart",
          ),
        ],
      ),
      body: Stack(
        children: [
          const BackgroundBlobs(),
          if (_starting)
            const Center(child: CircularProgressIndicator())
          else
            Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    itemCount: _messages.length + (_sending ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (_sending && i == _messages.length)
                        return const _TypingBubble();
                      return _ChatBubble(m: _messages[i]);
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.95),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                                color: FluentzColors.navy.withOpacity(0.08)),
                          ),
                          child: TextField(
                            controller: _controller,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: "Type your message…",
                              hintStyle: TextStyle(
                                color: FluentzColors.navy.withOpacity(0.45),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _sending ? null : _send,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: FluentzColors.navy,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                        ),
                        child: const Icon(Icons.send, size: 18),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _finishScenarioAndReward({
  required int turns,
  required int mistakesTotal,
  required int mistakesFixed,
  required int hintsUsed,
}) async {
  try {
    final url = Uri.parse("${_baseUrl()}/scenario/finish");

    final res = await http.post(
      url,
      headers: const {"Content-Type": "application/json"},
      body: jsonEncode({
        "user_id": widget.userId.toString(),
        "session_id": _sessionId,
        "scenario_id": widget.scenarioId,
        "title": widget.scenarioTitle,
        "turns": turns,
        "mistakes_total": mistakesTotal,
        "mistakes_fixed": mistakesFixed,
        "hints_used": hintsUsed,
      }),
    );

    if (!mounted) return;

    if (res.statusCode != 200) {
      showAuthError(context, "Failed to save scenario points: ${res.body}");
      return;
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final gained = data["points_gained"] ?? 0;
    final total = data["total_points"] ?? 0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Scenario completed 🎉",
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 10),
            Text("+$gained points",
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22)),
            const SizedBox(height: 6),
            Text("Total points: $total",
                style: TextStyle(color: FluentzColors.navy.withOpacity(.7), fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: FluentzColors.navy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () {
                  Navigator.pop(context); // close sheet
                  Navigator.pop(context); // exit scenario chat
                },
                child: const Text("Done", style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ),
    );
  } catch (_) {
    if (!mounted) return;
    showAuthError(context, "Network error while saving scenario points.");
  }
}
}

class _Highlight {
  final int start;
  final int end;
  final String suggest;
  const _Highlight({required this.start, required this.end, required this.suggest});
}

/// Builds text spans with red underline (only the wrong part).
List<TextSpan> _buildHighlightedSpans({
  required String text,
  required List<_Highlight> highlights,
  required TextStyle baseStyle,
}) {
  if (highlights.isEmpty) {
    return [TextSpan(text: text, style: baseStyle)];
  }

  // sort + clamp
  final hs = [...highlights]
    ..sort((a, b) => a.start.compareTo(b.start));

  final spans = <TextSpan>[];
  int cursor = 0;

  for (final h in hs) {
    final s = h.start.clamp(0, text.length);
    final e = h.end.clamp(0, text.length);
    if (e <= s) continue;

    if (cursor < s) {
      spans.add(TextSpan(text: text.substring(cursor, s), style: baseStyle));
    }

    spans.add(
      TextSpan(
        text: text.substring(s, e),
        style: baseStyle.copyWith(
          color: Colors.red,
          decoration: TextDecoration.underline,
          decorationColor: Colors.red,
          decorationThickness: 2,
        ),
      ),
    );

    cursor = e;
  }

  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: baseStyle));
  }

  return spans;
}

class _Msg {
  final String localId; // used to update the same user bubble after response
  final bool fromAi;
  final String kind; // user | chat | tip | alert | correction
  final String text;
  final List<_Highlight> highlights;

  const _Msg({
    required this.localId,
    required this.fromAi,
    required this.kind,
    required this.text,
    this.highlights = const [],
  });

  _Msg copyWith({
    String? text,
    List<_Highlight>? highlights,
    String? kind,
  }) {
    return _Msg(
      localId: localId,
      fromAi: fromAi,
      kind: kind ?? this.kind,
      text: text ?? this.text,
      highlights: highlights ?? this.highlights,
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.m});
  final _Msg m;

  @override
  Widget build(BuildContext context) {
    final isAi = m.fromAi;

    final baseStyle = TextStyle(
      color: isAi ? FluentzColors.navy : Colors.white,
      fontWeight: FontWeight.w600,
      height: 1.25,
    );

    final showHighlights = !isAi && m.highlights.isNotEmpty;

    return Align(
      alignment: isAi ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: isAi ? Colors.white.withOpacity(0.95) : FluentzColors.navy.withOpacity(0.92),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: FluentzColors.navy.withOpacity(0.06)),
        ),
        child: showHighlights
            ? RichText(
                text: TextSpan(
                  children: _buildHighlightedSpans(
                    text: m.text,
                    highlights: m.highlights,
                    baseStyle: baseStyle,
                  ),
                ),
              )
            : Text(m.text, style: baseStyle),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: FluentzColors.navy.withOpacity(0.06)),
        ),
        child: Text(
          "Typing…",
          style: TextStyle(
            color: FluentzColors.navy.withOpacity(0.7),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

