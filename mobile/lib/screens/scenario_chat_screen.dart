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

  // Optional
  final String setting;
  final int userId;

  @override
  State<ScenarioChatScreen> createState() => _ScenarioChatScreenState();
}

class _ScenarioChatScreenState extends State<ScenarioChatScreen> {
  static const int _backendPort = 8000;

  final TextEditingController _controller = TextEditingController();

  bool _starting = true;
  bool _sending = false;

  String? _sessionId;
  final List<_Msg> _messages = [];

  // Professional TTS playback (audio bytes returned with scenario endpoints)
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
    super.dispose();
  }

  Future<void> _startScenario() async {
    setState(() => _starting = true);

    try {
      final url = Uri.parse("${_baseUrl()}/scenario/start");

      final body = {
        "user_id": widget.userId,
        "scenario_id": widget.scenarioId,
        "title": widget.scenarioTitle,
        "setting": widget.setting.isNotEmpty ? widget.setting : "Unknown setting",
        "description": widget.description,
        "user_role": widget.userRole,
        "ai_role": widget.aiRole,
        "keywords": widget.keywords,
      };

      final res = await http.post(
        url,
        headers: const {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      if (!mounted) return;

      if (res.statusCode != 200) {
        showAuthError(context, "Failed to start scenario: ${res.body}");
        setState(() => _starting = false);
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      _sessionId = data["session_id"]?.toString();

      final reply = data["reply"]?.toString() ?? "";
      final audioB64 = data["audio_base64"]?.toString() ?? "";

      setState(() {
        _messages.clear();
        if (reply.isNotEmpty) {
          _messages.add(_Msg(fromAi: true, text: reply));
        }
        _starting = false;
      });

      // 🔊 Play immediately (no second request)
      if (audioB64.isNotEmpty) {
        await _playAudioBase64(audioB64);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _starting = false);
      showAuthError(context, "Cannot reach server. Make sure backend is running.");
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending || _starting) return;

    if (_sessionId == null) {
      showAuthError(context, "Scenario session is not ready yet.");
      return;
    }

    setState(() {
      _sending = true;
      _messages.add(_Msg(fromAi: false, text: text));
      _controller.clear();
    });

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
      final reply = data["reply"]?.toString() ?? "";
      final audioB64 = data["audio_base64"]?.toString() ?? "";

      setState(() {
        if (reply.isNotEmpty) {
          _messages.add(_Msg(fromAi: true, text: reply));
        }
        _sending = false;
      });

      // 🔊 Play immediately (no second request)
      if (audioB64.isNotEmpty) {
        await _playAudioBase64(audioB64);
      }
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

      // Stop previous playback to avoid overlap
      await _audioPlayer.stop();

      // Play from bytes
      await _audioPlayer.play(BytesSource(bytes));
    } catch (_) {
      // ignore
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      appBar: AppBar(
        backgroundColor: FluentzColors.lightYellow,
        elevation: 0,
        foregroundColor: FluentzColors.navy,
        title: Text(
          widget.scenarioTitle,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: _ttsEnabled ? "Mute voice" : "Unmute voice",
            icon: Icon(_ttsEnabled ? Icons.volume_up : Icons.volume_off),
            onPressed: () async {
              setState(() => _ttsEnabled = !_ttsEnabled);
              if (!_ttsEnabled) {
                await _audioPlayer.stop();
              }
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
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    itemCount: _messages.length + (_sending ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (_sending && i == _messages.length) {
                        return const _TypingBubble();
                      }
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
                            border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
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
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
}

class _Msg {
  final bool fromAi;
  final String text;
  _Msg({required this.fromAi, required this.text});
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.m});
  final _Msg m;

  @override
  Widget build(BuildContext context) {
    final isAi = m.fromAi;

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
        child: Text(
          m.text,
          style: TextStyle(
            color: isAi ? FluentzColors.navy : Colors.white,
            fontWeight: FontWeight.w600,
            height: 1.25,
          ),
        ),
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