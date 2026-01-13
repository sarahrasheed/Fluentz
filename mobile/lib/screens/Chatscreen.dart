
import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
//import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'package:web_socket_channel/io.dart';

class ChatDetailScreen extends StatefulWidget {
  final String currentUserId;
  final String receiverId;
  final String receiverName;

  final List<Map<String, dynamic>> messages;

  const ChatDetailScreen({
    Key? key,
    required this.currentUserId,
    required this.receiverId, required this.receiverName,required this.messages,
  }) : super(key: key);

  @override
  State<ChatDetailScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatDetailScreen> with TickerProviderStateMixin {
  final TextEditingController msgCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // ===== WebSocket =====
  late IOWebSocketChannel channel;
  StreamSubscription? _sub;

  // final AudioPlayer _audioPlayer = AudioPlayer();
  late List<Map<String, dynamic>> messages;

  // ===== Colors =====
  final Color bg = const Color(0xFF121212);
  final Color bubbleMe = const Color(0xFF0A84FF);
  final Color bubbleOther = const Color(0xFF1F2633);
  final Color errorBubble = const Color(0xFFFF5722);



  @override
  void initState() {
    super.initState();
    messages = List<Map<String, dynamic>>.from(widget.messages);

    channel = IOWebSocketChannel.connect(
      "ws://10.0.2.2:8000/ws?user_id=${widget.currentUserId}",
    );

    _sub = channel.stream.listen((raw) {
      print("🔥 WS RAW => $raw");


      try {
        final data = raw is String ? jsonDecode(raw) : raw;
        final action = data["action"]?.toString() ?? "";
        final payload = data["payload"] ?? {};
        print("🟡 ACTION => ${data["action"]}");
        print("🟢 PAYLOAD => ${data["payload"]}");

        // ========== HANDLE CORRECTED MESSAGE ==========

        if (action == "message_with_errors" || action == "message") {
          final p = payload;

          setState(() {
            messages.add({
              "_id": p["_id"]?.toString() ??
                  p["message_id"]?.toString() ?? "",
              "sender_id": p["sender_id"]?.toString() ?? "",
              "receiver_id": p["receiver_id"]?.toString() ?? "",
              "text": p["text"]?.toString() ??
                  p["message"]?.toString() ?? "",
              "errors": p["errors"] ?? {},
              "learning_state": p["learning_state"] ?? "locked",
              "is_corrected": p["is_corrected"] ?? false,
              "created_at": p["created_at"] ??
                  DateTime.now().toIso8601String(),
            });
          });

          _scrollToBottom();
          return;
        }



        if (action == "corrected_message" && payload is Map) {
          final originalId = payload["original_message_id"]?.toString() ?? "";
          final correctedText = payload["text"]?.toString() ?? "";

          if (payload["sender_id"] == widget.receiverId) {
            _showLuxuryDialog(
              title: "✅ Correct",
              message: "You fixed the mistake correctly.",
              icon: Icons.check_circle_outline,
              gradient: const LinearGradient(
                colors: [Colors.greenAccent, Colors.tealAccent],
              ),
            );
          }

          setState(() {
            messages.add({
              "sender_id": widget.receiverId,
              "receiver_id": widget.currentUserId,
              "text": correctedText,
              "is_corrected": true,
              "created_at": DateTime.now().toIso8601String(),
            });
          });

          setState(() {
            final msg =
            messages.firstWhere((m) => m["_id"] == originalId, orElse: () => {});
            if (msg.isNotEmpty) {
              msg["learning_state"] = "revealed";
              msg["is_corrected"] = true;
            }
          });

          _scrollToBottom();
        }

        if (action == "correction_result") {
          final status = payload["status"]?.toString() ?? "";

          showDialog(
            context: context,
            builder: (_) => AlertDialog(
              title: Text(
                status == "correct" ? "✅ Correct" : "❌ Incorrect",
              ),
              content: status == "wrong"
                  ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Correct answer:",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    payload["correct"]?.toString() ?? "",
                    style: const TextStyle(color: Colors.green),
                  ),
                  const SizedBox(height: 8),
                  Text(payload["reason"]?.toString() ?? ""),
                ],
              )
                  : Text(payload["message"]?.toString() ?? "Correct fix"),
            ),
          );
        }

        if (action == "self_learning_hint" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          setState(() {
            final msg = messages.firstWhere((m) => m["_id"] == msgId, orElse: () => {});
            if (msg.isNotEmpty) {
              msg["errors"] = payload["errors"] ?? {};
              msg["learning_state"] = "revealed";
            }
          });
          _showLuxurySnack("💡 Tap the highlighted word to see the correction");
        }

        if (action == "tts" && payload["audio"] != null) {
          _playBase64Audio(payload["audio"]?.toString() ?? "");
        }
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _scrollController.dispose();
    //_audioPlayer.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 150), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }
  void _send(Map<String, dynamic> data) {
    channel.sink.add(jsonEncode(data));
  }

  void _sendMessage(String text) {
    _send({
      "action": "send_message",
      "payload": {
        "sender_id": widget.currentUserId,
        "receiver_id": widget.receiverId,
        "text": text,
      }
    });
    msgCtrl.clear();
    _scrollToBottom();
  }
  Future<void> _playBase64Audio(String b64) async {
    if (b64.isEmpty) return;
    final bytes = base64Decode(b64);
    final dir = await getTemporaryDirectory();
    final file = File("${dir.path}/tts.mp3");
    await file.writeAsBytes(bytes);
    // await _audioPlayer.play(DeviceFileSource(file.path));
  }

  Color errorColor(dynamic type) {
    final t = type?.toString() ?? "";
    switch (t) {
      case "grammar":
        return Colors.redAccent.shade400;
      case "spelling":
        return Colors.orangeAccent.shade200;
      case "punctuation":
        return Colors.lightBlueAccent.shade100;
      case "word_choice":
        return Colors.purpleAccent.shade100;
      default:
        return Colors.amberAccent.shade100;
    }
  }

  // ================== MESSAGE BUBBLE ==================
  Widget _messageBubble(Map<String, dynamic> msg) {
    final isMe = msg["sender_id"] == widget.currentUserId;
    print("ME=${widget.currentUserId} MSG_FROM=${msg["sender_id"]}");

    final Map<String, dynamic> errorsMap = Map<String, dynamic>.from(msg["errors"] ?? {});
    final List errors = [
      ...(errorsMap["grammar"] ?? []),
      ...(errorsMap["spelling"] ?? []),
      ...(errorsMap["punctuation"] ?? []),
      ...(errorsMap["word_choice"] ?? []),
    ];
    final text = msg["text"]?.toString() ?? "";
    final words = text.split(RegExp(r'(\s+)'));
    List<InlineSpan> spans = [];

    for (var w in words) {
      final clean = w.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
      Map<String, dynamic>? err;
      for (final e in errors) {
        if ((e["word"]?.toString().toLowerCase() ?? "") == clean) {
          err = Map<String, dynamic>.from(e);
          break;

        }

      }
      if (err != null) {
        spans.add(
          TextSpan(
            text: w,
            recognizer: TapGestureRecognizer()
              ..onTap = () => _onErrorTap(msg, err!),
            style: TextStyle(
              color: errorColor(err?["type"]),
              fontWeight: FontWeight.bold,
              decoration: TextDecoration.underline,
              decorationColor: Colors.white24,
              decorationThickness: 2,
              shadows: const [
                Shadow(
                  color: Colors.black26,
                  offset: Offset(1, 1),
                  blurRadius: 2,
                ),
              ],
            ),
          ),
        );
      }


      else {
        spans.add(TextSpan(
          text: w,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            height: 1.4,
            shadows: [Shadow(color: Colors.black26, offset: Offset(0.5, 0.5), blurRadius: 1)],
          ),
        ));
      }
    }

    return TweenAnimationBuilder<Offset>(
      tween: Tween(begin: isMe ? const Offset(1, 0) : const Offset(-1, 0), end: Offset.zero),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutBack,
      builder: (context, offset, child) {
        return FractionalTranslation(
          translation: offset,
          child: child,
        );
      },
      child: GestureDetector(
        onLongPress: () => _showMessageActions(context, msg),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
          alignment: _dir(text) == TextDirection.rtl
              ? Alignment.centerRight
              : Alignment.centerLeft,

          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isMe
                  ? [bubbleMe.withOpacity(0.95), bubbleMe]
                  : [bubbleOther.withOpacity(0.95), bubbleOther],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(24),
              topRight: const Radius.circular(24),
              bottomLeft: isMe ? const Radius.circular(24) : const Radius.circular(6),
              bottomRight: isMe ? const Radius.circular(6) : const Radius.circular(24),
            ),
            boxShadow: const [
              BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(3, 3)),
              BoxShadow(color: Colors.white10, blurRadius: 2, offset: Offset(-1, -1)),
            ],
          ),
          child: Directionality(
            textDirection: _dir(text),
            child: RichText(
              text: TextSpan(children: spans),
            ),
          ),

        ),
      ),
    );
  }

  void _showMessageActions(BuildContext context, Map<String, dynamic> msg) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: bg.withOpacity(0.95),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: const [
            BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(2, 2)),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _actionTile(
                icon: Icons.translate,
                text: "Translate",
                onTap: () => Navigator.pop(context),
              ),
              _actionTile(
                icon: Icons.spellcheck,
                text: "Correct sentence",
                onTap: () => Navigator.pop(context),
              ),
              _actionTile(
                icon: Icons.volume_up,
                text: "Text to speech",
                onTap: () => Navigator.pop(context),
              ),
              _actionTile(
                icon: Icons.copy,
                text: "Copy",
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg["text"] ?? ""));
                  Navigator.pop(context);
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionTile({required IconData icon, required String text, required VoidCallback onTap}) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
      onTap: onTap,
      hoverColor: Colors.white12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
    );
  }


  void _showLuxuryDialog({
    required String title,
    required String message,
    required IconData icon,
    LinearGradient? gradient,
    List<Widget>? actions,
  }) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Dialog",
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, anim1, anim2) => const SizedBox.shrink(),
      transitionBuilder: (context, anim1, anim2, child) {
        return Opacity(
          opacity: anim1.value,
          child: Transform.scale(
            scale: anim1.value,
            child: Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: gradient ?? LinearGradient(colors: [Colors.blueAccent, Colors.cyanAccent]),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(3, 3)),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 50, color: Colors.white),
                    const SizedBox(height: 12),
                    Text(title,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    Text(message, style: const TextStyle(color: Colors.white70, fontSize: 16), textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    if (actions != null)
                      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: actions)
                    else
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text("OK", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      )
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showLuxurySnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: bg.withOpacity(0.95),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Row(
          children: [
            const Icon(Icons.lightbulb_outline, color: Colors.yellowAccent),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: const TextStyle(color: Colors.white))),
          ],
        ),
      ),
    );
  }

  void _onErrorTap(Map<String, dynamic> msg, Map<String, dynamic> err) {
    final String senderId = msg["sender_id"]?.toString() ?? "";
    final String receiverId = msg["receiver_id"]?.toString() ?? "";
    final String learningState = msg["learning_state"] ?? "locked";

    if (learningState == "revealed") {
      _showCorrection(err);
      return;
    }

    if (widget.currentUserId == senderId) return;
    if (widget.currentUserId != receiverId) return;

    _showLuxuryDialog(
      title: "Fix the sentence?",
      message: "Try to correct the highlighted word.",
      icon: Icons.edit_outlined,
      gradient: const LinearGradient(
        colors: [Colors.purpleAccent, Colors.deepPurpleAccent],
      ),
      actions: [
        // ===== I DON'T KNOW =====
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            _send({
              "action": "correction_failed",
              "payload": {
                "message_id": msg["_id"],
              }
            });
          },
          child: const Text(
            "I don't know",
            style: TextStyle(color: Colors.white70),
          ),
        ),

        // ===== TRY =====
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            _openCorrectionEditor(msg);
          },
          child: const Text(
            "Try",
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );

  }

  void _openCorrectionEditor(Map<String, dynamic> msg) {
    final ctrl = TextEditingController(text: msg["text"]?.toString() ?? "");
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text("Fix the sentence", style: TextStyle(color: Colors.white, fontSize: 18)),
            const SizedBox(height: 12),
            Directionality(
              textDirection: _dir(ctrl.text),
              child: TextField(
                controller: ctrl,
                keyboardType: TextInputType.multiline,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.none,
                enableSuggestions: true,
                autocorrect: true,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  height: 1.4,
                  fontFamily: "Roboto",
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white12,
                  hintText: "Fix the sentence…",
                  hintStyle: const TextStyle(color: Colors.white54),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),

            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                backgroundColor: bubbleMe,
              ),
              onPressed: () {
                _send({
                  "action": "correction_attempt",
                  "payload": {
                    "message_id": msg["_id"],
                    "text": ctrl.text.trim(),
                    "sender_id": widget.currentUserId
                  }
                });
                Navigator.pop(context);
              },
              child: const Text("Submit", style: TextStyle(fontSize: 16)),
            )
          ]),
        ),
      ),
    );
  }

  void _handleCorrectionResult(Map<String, dynamic> payload) {
    final bool success = payload["success"] == true;
    if (!success) {
      _showLuxuryDialog(
        title: "❌ Wrong correction",
        message: "Correct sentence: ${payload["corrected"] ?? ""}\nYour correction is not correct.",
        icon: Icons.cancel_outlined,
        gradient: LinearGradient(colors: [Colors.redAccent, Colors.orangeAccent]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("View Correction", style: TextStyle(color: Colors.white)),
          ),
        ],
      );
    }
  }

  void _showCorrection(Map<String, dynamic> err) {
    _showLuxuryDialog(
      title: "Correction",
      message: "❌ ${err["word"] ?? "—"}\n✅ ${err["replacement"] ?? "—"}\nℹ ${err["message"] ?? "No explanation"}",
      icon: Icons.rule,
      gradient: LinearGradient(colors: [Colors.tealAccent, Colors.cyanAccent]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lastMsg = messages.isNotEmpty ? messages.last : null;
    bool hasUncorrectedError = false;
    if (lastMsg != null &&
        lastMsg["errors"] != null &&
        lastMsg["errors"] is Map<String, dynamic>) {
      final errorsMap = Map<String, dynamic>.from(lastMsg["errors"]);
      final totalErrors = [
        ...(errorsMap["grammar"] ?? []),
        ...(errorsMap["spelling"] ?? []),
        ...(errorsMap["punctuation"] ?? []),
        ...(errorsMap["word_choice"] ?? []),
      ];
      hasUncorrectedError = totalErrors.isNotEmpty &&
          (lastMsg["learning_state"]?.toString() != "revealed");
    }


    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: bubbleOther,
              child: Text(
                widget.receiverName[0].toUpperCase(),
                style: const TextStyle(color: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.receiverName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white, // ✅ مهم
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  "Online",
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.greenAccent, // ✅ واضح
                  ),
                ),
              ],
            ),
          ],
        ),
      ),

      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(vertical: 12),
              itemCount: messages.length,
              itemBuilder: (_, i) => _messageBubble(messages[i]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.white12,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child:Directionality(
                      textDirection: _dir(msgCtrl.text),
                      child: TextField(
                        controller: msgCtrl,
                        keyboardType: TextInputType.multiline,
                        minLines: 1,
                        maxLines: 5,
                        textAlign: TextAlign.start,
                        textCapitalization: TextCapitalization.none,
                        enableSuggestions: true,
                        autocorrect: true,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          height: 1.4,
                          fontFamily: "Roboto",
                        ),
                        decoration: const InputDecoration(
                          hintText: "Type a message...",
                          hintStyle: TextStyle(color: Colors.white54),
                          border: InputBorder.none,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),

                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    if (hasUncorrectedError) {
                      _showLuxurySnack("⚠ Please correct the highlighted error before sending.");
                      return;
                    }
                    if (msgCtrl.text.trim().isNotEmpty) {
                      _sendMessage(msgCtrl.text.trim());
                      msgCtrl.clear();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: hasUncorrectedError
                            ? [Colors.grey, Colors.grey.shade600]
                            : [bubbleMe, bubbleMe.withOpacity(0.8)],
                      ),
                      shape: BoxShape.circle,
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(2, 2))],
                    ),
                    child: Icon(
                      Icons.send,
                      color: hasUncorrectedError ? Colors.white54 : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),

    );

  }

  TextDirection _dir(String text) {
    final rtl = RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]');
    return rtl.hasMatch(text) ? TextDirection.rtl : TextDirection.ltr;
  }

}