import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:web_socket_channel/io.dart';

class ChatDetailScreen extends StatefulWidget {
  final String currentUserId;
  final String receiverId;
  final String receiverName;
  final List<Map<String, dynamic>> messages;

  const ChatDetailScreen({
    Key? key,
    required this.currentUserId,
    required this.receiverId,
    required this.receiverName,
    required this.messages,
  }) : super(key: key);

  @override
  State<ChatDetailScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatDetailScreen>
    with TickerProviderStateMixin {
  final TextEditingController msgCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Map<String, dynamic>? _myProgress;

  // drafts to reopen editors after AI rejection
  final Map<String, String> _explanationDrafts = {};
  final Map<String, String> _exampleDrafts = {};
  final Map<String, String> _peerHintDrafts = {};
  final Map<String, String> _retryDrafts = {};


  // ===== WebSocket =====
  late IOWebSocketChannel channel;
  StreamSubscription? _sub;

  late List<Map<String, dynamic>> messages;

  // ===== Send Flow (Precheck + 2 tries) =====
  bool _awaitingPrecheck = false;
  int _senderAttemptsLeft = 2;

  // آخر نتيجة Precheck لتظهر في الـ Composer Panel
  bool _showComposerPanel = false;
  int _lastTotalErrors = 0;
  Map<String, dynamic> _lastErrors = {
    "grammar": [],
    "spelling": [],
    "punctuation": [],
    "word_choice": [],
  };

  // ===== Colors =====
  final Color bg = const Color(0xFF0E0F13);
  final Color bubbleMe = const Color(0xFF0A84FF);
  final Color bubbleOther = const Color(0xFF1A2232);

  @override
  void initState() {
    super.initState();
    messages = List<Map<String, dynamic>>.from(widget.messages);

    channel = IOWebSocketChannel.connect(
      "ws://10.0.2.2:8000/ws?user_id=${widget.currentUserId}",
    );

    _sub = channel.stream.listen((raw) {
      try {
        final data = raw is String ? jsonDecode(raw) : raw;
        final action = data["action"]?.toString() ?? "";
        final payload = data["payload"] ?? {};

        // ================== PROGRESS UPDATE ==================
        if (action == "progress_update" && payload is Map) {
          setState(() {
            _myProgress = Map<String, dynamic>.from(payload);
          });
          return;
        }

        // ================== RETRY REQUESTED (SENDER SIDE) ✅ NEW ==================
        if (action == "retry_sentence_requested" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          _openRetrySentenceEditor(msgId);
          HapticFeedback.mediumImpact();
          return;
        }

        // ================== EXPLANATION REQUIRED (RECEIVER SIDE) ✅ NEW ==================
        if (action == "explanation_required" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          _openExplanationEditor(msgId);
          HapticFeedback.mediumImpact();
          return;
        }

        // ================== EXPLANATION ADDED (BOTH) ✅ NEW ==================
        if (action == "explanation_added" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          final exp = payload["explanation"]?.toString() ?? "";
          setState(() {
            final msg =
            messages.firstWhere((m) => m["_id"] == msgId, orElse: () => {});
            if (msg.isNotEmpty) {
              if (payload["ai_review"] != null) {
                msg["explanation_ai_review"] = payload["ai_review"];
              }
            }
          });
          _showLuxurySnack("🧠 Explanation added");
          return;
        }

        // ================== EXPLANATION REJECTED (AI review) ✅ NEW ==================
        if (action == "explanation_rejected" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          final feedback = payload["feedback"]?.toString() ?? "Please improve your explanation.";
          final score = payload["score"]?.toString() ?? "";
          final issues = (payload["issues"] ?? []) as List;

          _showLuxuryDialog(
            title: "✍️ Improve your explanation",
            message: "AI feedback${score.isNotEmpty ? ' (score: $score)' : ''}:\n$feedback${issues.isNotEmpty ? '\n\nIssues:\n- ' + issues.join('\n- ') : ''}",
            icon: Icons.auto_fix_high,
            gradient: const LinearGradient(
              colors: [Colors.purpleAccent, Colors.blueAccent],
            ),
          );

          final draft = _explanationDrafts[msgId] ?? "";
          Future.delayed(const Duration(milliseconds: 250), () {
            _openExplanationEditor(msgId, initialText: draft);
          });
          return;
        }

        // ================== EXAMPLE REQUESTED (SENDER WRITES EXAMPLE) ✅ NEW ==================
        if (action == "example_requested" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          final ruleType = payload["rule_type"]?.toString() ?? "grammar";
          _openRuleExampleEditor(msgId, ruleType);
          HapticFeedback.mediumImpact();
          return;
        }

        // ================== EXAMPLE RECEIVED (RECEIVER SIDE) ✅ NEW ==================
        if (action == "example_received" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          final ruleType = payload["rule_type"]?.toString() ?? "grammar";
          final text = payload["text"]?.toString() ?? "";

          setState(() {
            final msg = messages.firstWhere((m) => m["_id"] == msgId, orElse: () => {});
            if (msg.isNotEmpty) {
              final list = (msg["rule_examples"] ?? []) as List;
              list.add({
                "rule_type": ruleType,
                "text": text,
                "created_at": payload["created_at"] ?? DateTime.now().toIso8601String(),
              });
              msg["rule_examples"] = list;
            }
          });

          _showLuxurySnack("📘 Example received");
          return;
        }

        // ================== PEER HINT REQUESTED (RECEIVER WRITES HINT) ==================
        if (action == "peer_hint_requested" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          _openPeerHintEditor(msgId, payload["hints_left"] ?? 2);
          return;
        }

        // ================== SENDER HINT (AI hint) ==================
        if (action == "sender_hint" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          setState(() {
            final msg =
            messages.firstWhere((m) => m["_id"] == msgId, orElse: () => {});
            if (msg.isNotEmpty) {
              msg["errors"] = payload["errors"] ?? {};
              msg["sender_hints_left"] = payload["sender_hints_left"] ?? 0;
            }
          });
          HapticFeedback.lightImpact();
          _showLuxurySnack("💡 Hint received");
          return;
        }

        // ================== PEER HINT RECEIVED (SENDER SIDE) ==================
        if (action == "peer_hint" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          final hint = payload["text"]?.toString() ?? "";

          setState(() {
            final msg =
            messages.firstWhere((m) => m["_id"] == msgId, orElse: () => {});
            if (msg.isNotEmpty) {
              final list = (msg["peer_hints"] ?? []) as List;
              list.add({
                "text": hint,
                "created_at":
                payload["created_at"] ?? DateTime.now().toIso8601String(),
              });
              msg["peer_hints"] = list;
              msg["peer_hints_left"] = payload["peer_hints_left"] ?? msg["peer_hints_left"];
            }
          });

          _showLuxurySnack("💬 Hint received");
          return;
        }

        // ================== PRECHECK RESULT ==================
        if (action == "precheck_result" && payload is Map) {
          _awaitingPrecheck = false;

          final status = payload["status"]?.toString() ?? "";
          final totalErrors = (payload["total_errors"] ?? 0) as int;
          final attemptsLeft = (payload["sender_attempts_left"] ?? 2) as int;
          final text = payload["text"]?.toString() ?? msgCtrl.text.trim();

          final errors = Map<String, dynamic>.from(payload["errors"] ?? {});
          _lastErrors = {
            "grammar": errors["grammar"] ?? [],
            "spelling": errors["spelling"] ?? [],
            "punctuation": errors["punctuation"] ?? [],
            "word_choice": errors["word_choice"] ?? [],
          };
          _lastTotalErrors = totalErrors;
          _senderAttemptsLeft = attemptsLeft;

          if (status == "clean") {
            // إرسال مباشر
            _send({
              "action": "send_anyway",
              "payload": {
                "sender_id": widget.currentUserId,
                "receiver_id": widget.receiverId,
                "text": text,
              }
            });

            setState(() {
              _showComposerPanel = false;
            });

            msgCtrl.clear();
            HapticFeedback.selectionClick();
          } else {
            // افتح الـ panel الفخم
            setState(() {
              _showComposerPanel = true;
            });
            HapticFeedback.mediumImpact();
          }
          return;
        }

        // ================== SENDER FIX RESULT ==================
        if (action == "sender_fix_result" && payload is Map) {
          _awaitingPrecheck = false;

          final status = payload["status"]?.toString() ?? "";
          final totalErrors = (payload["total_errors"] ?? 0) as int;
          final attemptsLeft = (payload["sender_attempts_left"] ?? 0) as int;
          final text = payload["text"]?.toString() ?? "";

          final errors = Map<String, dynamic>.from(payload["errors"] ?? {});
          _lastErrors = {
            "grammar": errors["grammar"] ?? [],
            "spelling": errors["spelling"] ?? [],
            "punctuation": errors["punctuation"] ?? [],
            "word_choice": errors["word_choice"] ?? [],
          };
          _lastTotalErrors = totalErrors;
          _senderAttemptsLeft = attemptsLeft;

          if (status == "clean") {
            _send({
              "action": "send_anyway",
              "payload": {
                "sender_id": widget.currentUserId,
                "receiver_id": widget.receiverId,
                "text": text,
              }
            });

            setState(() {
              _showComposerPanel = false;
            });

            msgCtrl.clear();
            HapticFeedback.selectionClick();
          } else {
            // خلي الـ panel مفتوح مع attempts updated
            setState(() {
              _showComposerPanel = true;
            });
            HapticFeedback.lightImpact();
          }
          return;
        }

        // ================== MESSAGE (FINAL SEND + RETRY ATTEMPTS) ==================
        if (action == "message_with_errors" || action == "message") {
          final p = payload;

          setState(() {
            messages.add({
              "_id": p["_id"]?.toString() ?? p["message_id"]?.toString() ?? "",
              "sender_id": p["sender_id"]?.toString() ?? "",
              "receiver_id": p["receiver_id"]?.toString() ?? "",
              "text": p["text"]?.toString() ?? p["message"]?.toString() ?? "",
              "errors": p["errors"] ?? {},
              "learning_state": p["learning_state"] ?? "locked",
              "is_corrected": p["is_corrected"] ?? false,
              "sender_hints_left": p["sender_hints_left"] ?? 2,
              "peer_hints_left": p["peer_hints_left"] ?? 2,
              "peer_hints": p["peer_hints"] ?? [],
              "created_at": p["created_at"] ?? DateTime.now().toIso8601String(),
              // UI helper:
              "corrected_text": null,
              // ✅ NEW optional
              "message_type": p["message_type"],
              "retry_of": p["retry_of"],
              "retry_by": p["retry_by"],
              "explanation": p["explanation"],
              "language_name": p["language_name"],
              "primary_rule_type": p["primary_rule_type"],
              "explanation_ai_review": p["explanation_ai_review"],
              "rule_examples": p["rule_examples"] ?? [],
            });
          });

          _scrollToBottom();
          return;
        }

        // ================== RECEIVER FIX RESULT (ONE TRY) ==================
        if (action == "receiver_fix_result" && payload is Map) {
          final status = payload["status"]?.toString() ?? "";
          if (status == "correct") {
            _showLuxuryDialog(
              title: "✅ Correct",
              message: payload["message"]?.toString() ?? "Correct fix",
              icon: Icons.check_circle_outline,
              gradient: const LinearGradient(
                colors: [Colors.greenAccent, Colors.tealAccent],
              ),
            );
            HapticFeedback.mediumImpact();
          } else {
            _showLuxuryDialog(
              title: "❌ Incorrect",
              message:
              "Wrong fix.\n\n✅ Correct answer:\n${payload["correct"] ?? ""}\n\n${payload["reason"] ?? ""}",
              icon: Icons.cancel_outlined,
              gradient: const LinearGradient(
                colors: [Colors.redAccent, Colors.orangeAccent],
              ),
            );
            HapticFeedback.heavyImpact();
          }
          return;
        }

        // ================== REVEAL CORRECTION TO BOTH (IN-PLACE) ==================
        if (action == "reveal_correction" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          final correctedText = payload["text"]?.toString() ?? "";

          setState(() {
            final msg =
            messages.firstWhere((m) => m["_id"] == msgId, orElse: () => {});
            if (msg.isNotEmpty) {
              msg["learning_state"] = "revealed";
              msg["is_corrected"] = true;
              msg["corrected_text"] = correctedText; // يظهر تحت الرسالة
            }
          });

          _scrollToBottom();
          HapticFeedback.selectionClick();
          return;
        }

        // ================== TTS (optional legacy) ==================
        if (action == "tts" && payload is Map && payload["audio"] != null) {
          _playBase64Audio(payload["audio"]?.toString() ?? "");
          return;
        }
      } catch (_) {}
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  void dispose() {
    _sub?.cancel();
    _scrollController.dispose();
    msgCtrl.dispose();
    try {
      channel.sink.close();
    } catch (_) {}
    super.dispose();
  }

  // ================== SEND HELPERS ==================
  void _send(Map<String, dynamic> data) {
    channel.sink.add(jsonEncode(data));
  }

  void _startSendFlow(String text) {
    if (_awaitingPrecheck) return;
    _awaitingPrecheck = true;
    _senderAttemptsLeft = 2;

    setState(() {
      _showComposerPanel = false; // نخفيه مؤقتًا أثناء الفحص
    });

    _send({
      "action": "precheck_message",
      "payload": {
        "sender_id": widget.currentUserId,
        "receiver_id": widget.receiverId,
        "text": text,
      }
    });
  }

  void _senderTryFix() {
    final newText = msgCtrl.text.trim();
    if (newText.isEmpty) return;

    if (_senderAttemptsLeft <= 0) {
      HapticFeedback.heavyImpact();
      _showLuxurySnack("⚠ No attempts left. You can send as-is.");
      return;
    }

    _awaitingPrecheck = true;

    _send({
      "action": "sender_fix_attempt",
      "payload": {
        "sender_id": widget.currentUserId,
        "receiver_id": widget.receiverId,
        "text": newText,
        "attempts_left": _senderAttemptsLeft,
      }
    });
  }

  void _senderSendAsIs() {
    final text = msgCtrl.text.trim();
    if (text.isEmpty) return;

    _send({
      "action": "send_anyway",
      "payload": {
        "sender_id": widget.currentUserId,
        "receiver_id": widget.receiverId,
        "text": text,
      }
    });

    setState(() {
      _showComposerPanel = false;
      _lastTotalErrors = 0;
      _senderAttemptsLeft = 2;
      _lastErrors = {
        "grammar": [],
        "spelling": [],
        "punctuation": [],
        "word_choice": [],
      };
    });

    msgCtrl.clear();
    HapticFeedback.selectionClick();
  }

  // ================== RETRY UI ✅ NEW ==================
  void _openRetrySentenceEditor(String originalMessageId) {
    final ctrl = TextEditingController(text: _retryDrafts[originalMessageId] ?? "");
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
              "Try again (same rule)",
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: "Write a new sentence using the same rule…",
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                filled: true,
                fillColor: Colors.white12,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: bubbleMe,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: () {
                final text = ctrl.text.trim();
                _retryDrafts[originalMessageId] = text;
                if (text.isEmpty) return;


                _send({
                  "action": "submit_retry_sentence",
                  "payload": {
                    "message_id": originalMessageId,
                    "text": text,
                    "sender_id": widget.currentUserId,
                  }
                });

                Navigator.pop(context);
                HapticFeedback.selectionClick();
              },
              child: const Text(
                "Send",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          ]),
        ),
      ),
    );
  }

  // ================== EXPLANATION UI ✅ NEW ==================
  void _openExplanationEditor(String messageId, {String initialText = ""}) {
    final ctrl = TextEditingController(text: _explanationDrafts[messageId] ?? initialText);
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
              "Why is this correction correct?",
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: "Write a short explanation (1–2 lines)…",
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                filled: true,
                fillColor: Colors.white12,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: bubbleMe,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: () {
                final exp = ctrl.text.trim();
                if (exp.isEmpty) return;

                _explanationDrafts[messageId] = exp;



                _send({
                  "action": "submit_explanation",
                  "payload": {"message_id": messageId, "explanation": exp}
                });

                Navigator.pop(context);
                HapticFeedback.selectionClick();
              },
              child: const Text(
                "Send explanation",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          ]),
        ),
      ),
    );
  }


  // ================== RULE EXAMPLE UI ✅ NEW ==================
  void _openRuleExampleEditor(String messageId, String ruleType) {
    final ctrl = TextEditingController(text: _exampleDrafts[messageId] ?? "");
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              "Give another example ($ruleType)",
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 2,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: "Write a new sentence using the same rule…",
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                filled: true,
                fillColor: Colors.white12,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: bubbleMe,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: () {
                final text = ctrl.text.trim();
                if (text.isEmpty) return;

                _exampleDrafts[messageId] = text;

                _send({
                  "action": "sender_submit_example",
                  "payload": {
                    "message_id": messageId,
                    "text": text,
                    "rule_type": ruleType,
                    "sender_id": widget.currentUserId,
                  }
                });

                Navigator.pop(context);
                HapticFeedback.selectionClick();
              },
              child: const Text(
                "Send example",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          ]),
        ),
      ),
    );
  }

  // ================== PEER HINT EDITOR (receiver writes hint) ==================
  void _openPeerHintEditor(String messageId, int hintsLeft, {String initialText = ""}) {
    final ctrl = TextEditingController(text: _retryDrafts[messageId] ?? "");
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text("Give a hint (left: $hintsLeft)",
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: "Write a helpful hint without giving full answer…",
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                filled: true,
                fillColor: Colors.white12,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: bubbleMe),
              onPressed: () {
                final text = ctrl.text.trim();
                if (text.isEmpty) return;

                _send({
                  "action": "submit_peer_hint",
                  "payload": {"message_id": messageId, "text": text}
                });
                Navigator.pop(context);
              },
              child: const Text("Send hint"),
            )
          ]),
        ),
      ),
    );
  }

  // ================== AUDIO (optional) ==================
  Future<void> _playBase64Audio(String b64) async {
    if (b64.isEmpty) return;
    final bytes = base64Decode(b64);
    final dir = await getTemporaryDirectory();
    final file = File("${dir.path}/tts.mp3");
    await file.writeAsBytes(bytes);
  }

  // ================== UI HELPERS ==================
  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 120), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  Color errorColor(dynamic type) {
    final t = (type?.toString() ?? "").trim().toLowerCase();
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

  int _countErr(String key) {
    final list = (_lastErrors[key] ?? []);
    if (list is List) return list.length;
    return 0;
  }

  String _formatTime(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return "$h:$m";
    } catch (_) {
      return "";
    }
  }

  int _totalErrorsInMsg(Map<String, dynamic> msg) {
    final errorsMap = Map<String, dynamic>.from(msg["errors"] ?? {});
    final total = [
      ...(errorsMap["grammar"] ?? []),
      ...(errorsMap["spelling"] ?? []),
      ...(errorsMap["punctuation"] ?? []),
      ...(errorsMap["word_choice"] ?? []),
    ].length;
    return total;
  }

  // ================== LUX CHIP ==================
  Widget _chip({
    required String label,
    required int count,
    required Color color,
  }) {
    return AnimatedOpacity(
      opacity: count > 0 ? 1 : 0.35,
      duration: const Duration(milliseconds: 200),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withOpacity(0.18),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withOpacity(0.35), width: 1),
        ),
        child: Text(
          "$label: $count",
          style: TextStyle(
            color: Colors.white.withOpacity(count > 0 ? 0.95 : 0.65),
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  // ================== COMPOSER PANEL (LUX) ==================
  Widget _composerPanel() {
    final g = _countErr("grammar");
    final s = _countErr("spelling");
    final p = _countErr("punctuation");
    final w = _countErr("word_choice");

    final total = _lastTotalErrors;
    final attempts = _senderAttemptsLeft;

    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: _showComposerPanel
          ? Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF111722).withOpacity(0.96),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
          boxShadow: const [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 18,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // header row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.auto_fix_high,
                      color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Found $total issue(s)",
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    "Attempts: $attempts",
                    style: TextStyle(
                      color: attempts > 0
                          ? Colors.white.withOpacity(0.92)
                          : Colors.white.withOpacity(0.55),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    setState(() => _showComposerPanel = false);
                    HapticFeedback.selectionClick();
                  },
                  child: Icon(Icons.close,
                      color: Colors.white.withOpacity(0.75), size: 18),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chip(
                  label: "Grammar",
                  count: g,
                  color: Colors.redAccent,
                ),
                _chip(
                  label: "Spelling",
                  count: s,
                  color: Colors.orangeAccent,
                ),
                _chip(
                  label: "Punct",
                  count: p,
                  color: Colors.lightBlueAccent,
                ),
                _chip(
                  label: "Word",
                  count: w,
                  color: Colors.purpleAccent,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // actions
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _senderSendAsIs,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      backgroundColor: Colors.white.withOpacity(0.06),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                            color: Colors.white.withOpacity(0.08)),
                      ),
                    ),
                    child: Text(
                      "Send as-is",
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: attempts > 0 ? _senderTryFix : null,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      backgroundColor: bubbleMe,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.tips_and_updates,
                            color: Colors.white, size: 18),
                        SizedBox(width: 8),
                        Text(
                          "Try fix",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      )
          : const SizedBox.shrink(),
    );
  }

  // ================== MINI BUTTON (pill) ✅ NEW ==================
  Widget _pillButton({
    required IconData icon,
    required String text,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: Colors.white70),
            const SizedBox(width: 6),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================== MESSAGE BUBBLE ==================
  Widget _messageBubble(Map<String, dynamic> msg) {
    final isMe = msg["sender_id"] == widget.currentUserId;
    final text = msg["text"]?.toString() ?? "";
    final createdAt = msg["created_at"]?.toString() ?? "";
    final correctedText = msg["corrected_text"]?.toString();
    final learningState = msg["learning_state"]?.toString() ?? "locked";
    final isRevealed = learningState == "revealed";
    final isCorrected = correctedText != null && correctedText.trim().isNotEmpty;

    final messageType = (msg["message_type"] ?? "").toString();
    final isRetryAttempt = messageType == "retry_attempt";
    final retryOf = msg["retry_of"]?.toString();

    final explanation = msg["explanation"]?.toString();

    final ruleExamples = (msg["rule_examples"] ?? []) as List;
    final aiReview = msg["explanation_ai_review"];

    final Map<String, dynamic> errorsMap =
    Map<String, dynamic>.from(msg["errors"] ?? {});
    final List errors = [
      ...(errorsMap["grammar"] ?? []),
      ...(errorsMap["spelling"] ?? []),
      ...(errorsMap["punctuation"] ?? []),
      ...(errorsMap["word_choice"] ?? []),
    ];

    final totalErrors = errors.length;
    final isLocked = !isRevealed;

    // Roles
    final isReceiverHere =
        widget.currentUserId == (msg["receiver_id"]?.toString() ?? "");
    final isSenderHere =
        widget.currentUserId == (msg["sender_id"]?.toString() ?? "");

    // Peer hints
    final peerHints = (msg["peer_hints"] ?? []) as List;
    final peerHintsLeft = (msg["peer_hints_left"] ?? 2) is int
        ? (msg["peer_hints_left"] ?? 2)
        : int.tryParse(msg["peer_hints_left"].toString()) ?? 2;

    // ---------- styles ----------
    TextStyle normalStyle() => TextStyle(
      color: Colors.white.withOpacity(0.92),
      fontSize: 16,
      height: 1.4,
      shadows: const [
        Shadow(
          color: Colors.black26,
          offset: Offset(0.5, 0.5),
          blurRadius: 1,
        )
      ],
    );

    TextStyle highlightStyle(Map<String, dynamic> err) => TextStyle(
      color: errorColor(err["type"]),
      fontWeight: FontWeight.w800,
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
    );

    // ---------- build spans ----------
    final List<InlineSpan> spans = [];

    // Normalize errors to Map<String, dynamic>
    final normErrors = errors
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .cast<Map<String, dynamic>>()
        .toList();

    // Collect ranged errors (start/end)
    final ranged = <Map<String, dynamic>>[];
    for (final e in normErrors) {
      final s = e["start"];
      final en = e["end"];
      final si = (s is int) ? s : int.tryParse(s?.toString() ?? "");
      final ei = (en is int) ? en : int.tryParse(en?.toString() ?? "");
      if (si != null &&
          ei != null &&
          si >= 0 &&
          ei > si &&
          ei <= text.length) {
        final copy = Map<String, dynamic>.from(e);
        copy["start"] = si;
        copy["end"] = ei;
        copy["span"] = (copy["span"] ?? "").toString().isNotEmpty
            ? copy["span"]
            : text.substring(si, ei);
        ranged.add(copy);
      }
    }

    // If we have ranged errors -> highlight by character ranges
    if (ranged.isNotEmpty) {
      ranged.sort((a, b) {
        final sa = a["start"] as int;
        final sb = b["start"] as int;
        if (sa != sb) return sa.compareTo(sb);
        final ea = a["end"] as int;
        final eb = b["end"] as int;
        // longer first if same start
        return eb.compareTo(ea);
      });

      int cursor = 0;
      for (final err in ranged) {
        final int start = err["start"] as int;
        final int end = err["end"] as int;
        if (start < cursor) continue;

        if (cursor < start) {
          spans.add(TextSpan(
            text: text.substring(cursor, start),
            style: normalStyle(),
          ));
        }

        spans.add(TextSpan(
          text: text.substring(start, end),
          recognizer: TapGestureRecognizer()
            ..onTap = () => _onErrorTap(msg, err),
          style: highlightStyle(err),
        ));

        cursor = end;
      }

      if (cursor < text.length) {
        spans.add(TextSpan(
          text: text.substring(cursor),
          style: normalStyle(),
        ));
      }
    } else {
      // Fallback: old word matching (single-word only)
      final words = text.split(RegExp(r'(\s+)'));
      for (final w in words) {
        final clean = w
            .toLowerCase()
            .replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

        Map<String, dynamic>? err;
        for (final e in normErrors) {
          final ew = (e["word"] ?? e["span"] ?? "")
              .toString()
              .toLowerCase()
              .replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
          if (ew.isNotEmpty && ew == clean) {
            err = Map<String, dynamic>.from(e);
            break;
          }
        }

        if (err != null) {
          spans.add(TextSpan(
            text: w,
            recognizer: TapGestureRecognizer()
              ..onTap = () => _onErrorTap(msg, err!),
            style: highlightStyle(err),
          ));
        } else {
          spans.add(TextSpan(
            text: w,
            style: normalStyle(),
          ));
        }
      }
    }

    final bubbleGradient = LinearGradient(
      colors: isMe
          ? [bubbleMe.withOpacity(0.92), bubbleMe]
          : [bubbleOther.withOpacity(0.92), bubbleOther],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return TweenAnimationBuilder<Offset>(
      tween: Tween(
        begin: isMe ? const Offset(1, 0) : const Offset(-1, 0),
        end: Offset.zero,
      ),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOutBack,
      builder: (context, offset, child) {
        return FractionalTranslation(
          translation: offset,
          child: child,
        );
      },
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: GestureDetector(
          onLongPress: () => _showMessageActions(context, msg),
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.82,
            ),
            margin: const EdgeInsets.symmetric(vertical: 7, horizontal: 12),
            child: Column(
              crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                // ✅ Retry attempt badge
                if (isRetryAttempt) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.refresh,
                            size: 14, color: Colors.white70),
                        const SizedBox(width: 6),
                        Text(
                          retryOf != null && retryOf.isNotEmpty
                              ? "Retry attempt"
                              : "Try again",
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  padding:
                  const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
                  decoration: BoxDecoration(
                    gradient: bubbleGradient,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(24),
                      topRight: const Radius.circular(24),
                      bottomLeft:
                      isMe ? const Radius.circular(24) : const Radius.circular(8),
                      bottomRight:
                      isMe ? const Radius.circular(8) : const Radius.circular(24),
                    ),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.06),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 10,
                        offset: Offset(3, 6),
                      ),
                      BoxShadow(
                        color: Colors.white10,
                        blurRadius: 2,
                        offset: Offset(-1, -1),
                      ),
                    ],
                  ),
                  child: Directionality(
                    textDirection: _dir(text),
                    child: RichText(
                      text: TextSpan(children: spans),
                    ),
                  ),
                ),

                // ✅ Action buttons under message (educational)
                if (totalErrors > 0 && isLocked) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      // Receiver asks sender for another sentence
                      if (isReceiverHere && !isMe)
                        _pillButton(
                          icon: Icons.refresh,
                          text: "Ask for another sentence",
                          onTap: () {
                            _send({
                              "action": "request_retry_sentence",
                              "payload": {"message_id": msg["_id"]}
                            });
                            _showLuxurySnack("✅ Request sent");
                          },
                        ),

                      // Sender asks partner hint (manual)
                      if (isSenderHere && isMe && peerHintsLeft > 0)
                        _pillButton(
                          icon: Icons.lightbulb_outline,
                          text: "Ask partner hint ($peerHintsLeft)",
                          onTap: () {
                            _send({
                              "action": "ask_peer_hint",
                              "payload": {"message_id": msg["_id"]}
                            });
                            _showLuxurySnack("💬 Asking your partner for a hint…");
                          },
                        ),
                    ],
                  ),
                ],

                // ✅ Show peer hints (under bubble)
                if (peerHints.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("💡 Hint",
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontWeight: FontWeight.w800,
                                fontSize: 12)),
                        const SizedBox(height: 6),
                        Text(
                          peerHints.last["text"]?.toString() ?? "",
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.85), height: 1.35),
                        ),
                      ],
                    ),
                  )
                ],

                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isCorrected || isRevealed)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.08),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified,
                                size: 14,
                                color: Colors.white.withOpacity(0.85)),
                            const SizedBox(width: 6),
                            Text(
                              "Revealed",
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.85),
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (createdAt.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        _formatTime(createdAt),
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.55),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    ]
                  ],
                ),

                // ✅ Corrected section
                if (correctedText != null &&
                    correctedText.trim().isNotEmpty &&
                    isRevealed) ...[
                  const SizedBox(height: 8),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 260),
                    opacity: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withOpacity(0.08)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "✅ Corrected",
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Directionality(
                            textDirection: _dir(correctedText),
                            child: Text(
                              correctedText,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.88),
                                fontSize: 14,
                                height: 1.35,
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
                  ),

                  // ✅ Receiver can ask sender for another example on the same rule ✅ NEW
                  if (isReceiverHere && !isMe) ...[
                    const SizedBox(height: 8),
                    _pillButton(
                      icon: Icons.menu_book,
                      text: "Ask for another example",
                      onTap: () {
                        final ruleType =
                        (msg["primary_rule_type"] ?? "grammar").toString();
                        _send({
                          "action": "receiver_request_example",
                          "payload": {
                            "message_id": msg["_id"],
                            "rule_type": ruleType,
                          }
                        });
                        _showLuxurySnack("📨 Example request sent");
                      },
                    ),
                  ],
                ],

                // ✅ Explanation under corrected (if provided)
                if (explanation != null && explanation.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "🧠 Why",
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          explanation,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // ✅ Show received examples ✅ NEW
                if (ruleExamples.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "📘 Another example",
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          ruleExamples.last["text"]?.toString() ?? "",
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // ✅ Show AI review for explanation (if available) ✅ NEW
                if (aiReview is Map) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "🤖 AI review",
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Score: ${(aiReview["score"] ?? "").toString()}\n${(aiReview["feedback"] ?? "").toString()}",
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }


  // ================== BOTTOM SHEET ACTIONS ==================
  void _showMessageActions(BuildContext context, Map<String, dynamic> msg) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: bg.withOpacity(0.96),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
          boxShadow: const [
            BoxShadow(color: Colors.black45, blurRadius: 12, offset: Offset(2, 2)),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _actionTile(
                icon: Icons.copy,
                text: "Copy",
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg["text"] ?? ""));
                  Navigator.pop(context);
                  HapticFeedback.selectionClick();
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String text,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(
        text,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      ),
      onTap: onTap,
      hoverColor: Colors.white12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
    );
  }

  // ================== LUX UI ==================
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
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (context, anim1, anim2) => const SizedBox.shrink(),
      transitionBuilder: (context, anim1, anim2, child) {
        return Opacity(
          opacity: anim1.value,
          child: Transform.scale(
            scale: 0.94 + (0.06 * anim1.value),
            child: Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: gradient ??
                      const LinearGradient(
                        colors: [Colors.blueAccent, Colors.cyanAccent],
                      ),
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 14, offset: Offset(3, 6)),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 48, color: Colors.white),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      style: const TextStyle(color: Colors.white70, fontSize: 15),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    if (actions != null)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: actions,
                      )
                    else
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          "OK",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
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
        backgroundColor: bg.withOpacity(0.96),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Row(
          children: [
            const Icon(Icons.lightbulb_outline, color: Colors.yellowAccent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // ================== ERROR TAP LOGIC ==================
  void _onErrorTap(Map<String, dynamic> msg, Map<String, dynamic> err) {
    final String senderId = msg["sender_id"]?.toString() ?? "";
    final String receiverId = msg["receiver_id"]?.toString() ?? "";
    final String learningState = msg["learning_state"]?.toString() ?? "locked";

    final bool isSender = widget.currentUserId == senderId;
    final bool isReceiver = widget.currentUserId == receiverId;

    final int hintsLeft = (msg["sender_hints_left"] ?? 0) is int
        ? (msg["sender_hints_left"] ?? 0)
        : int.tryParse(msg["sender_hints_left"].toString()) ?? 0;

    // Sender can request AI hint (2 max)
    if (isSender && hintsLeft > 0) {
      _send({
        "action": "sender_request_hint",
        "payload": {"message_id": msg["_id"]}
      });
      HapticFeedback.lightImpact();
      return;
    }

    // If revealed, show correction details
    if (learningState == "revealed") {
      _showCorrection(err);
      HapticFeedback.selectionClick();
      return;
    }

    // Only receiver can try fixing (one try) or "I don't know"
    if (!isReceiver) return;

    _showLuxuryDialog(
      title: "Fix the sentence?",
      message: "One try only. If you don't know, AI will reveal the correction for both.",
      icon: Icons.edit_outlined,
      gradient: const LinearGradient(
        colors: [Colors.purpleAccent, Colors.deepPurpleAccent],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            _send({
              "action": "receiver_dont_know",
              "payload": {"message_id": msg["_id"]}
            });
            HapticFeedback.selectionClick();
          },
          child: const Text(
            "I don't know",
            style: TextStyle(color: Colors.white70),
          ),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            _openReceiverCorrectionEditor(msg);
            HapticFeedback.selectionClick();
          },
          child: const Text(
            "Try",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  void _openReceiverCorrectionEditor(Map<String, dynamic> msg) {
    final ctrl = TextEditingController(text: msg["text"]?.toString() ?? "");
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
              "Fix the sentence (1 try)",
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
            ),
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
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                backgroundColor: bubbleMe,
                elevation: 0,
              ),
              onPressed: () {

                _send({
                  "action": "receiver_fix_attempt",
                  "payload": {
                    "message_id": msg["_id"],
                    "text": ctrl.text.trim(),
                  }
                });
                Navigator.pop(context);
                HapticFeedback.selectionClick();
              },
              child: const Text("Submit", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            )
          ]),
        ),
      ),
    );
  }

  void _showCorrection(Map<String, dynamic> err) {
    _showLuxuryDialog(
      title: "Correction",
      message:
      "❌ ${err["word"] ?? "—"}\n✅ ${err["replacement"] ?? "—"}\n\nℹ ${err["message"] ?? "No explanation"}",
      icon: Icons.rule,
      gradient: const LinearGradient(colors: [Colors.tealAccent, Colors.cyanAccent]),
    );
  }

  // ================== BUILD ==================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    bubbleMe.withOpacity(0.9),
                    Colors.cyanAccent.withOpacity(0.8),
                  ],
                ),
              ),
              child: CircleAvatar(
                backgroundColor: Colors.transparent,
                child: Text(
                  widget.receiverName.isNotEmpty
                      ? widget.receiverName[0].toUpperCase()
                      : "?",
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                ),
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
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                _myProgress != null
                    ? Text(
                  "Level ${_myProgress!["level"]} · XP ${_myProgress!["xp"]}",
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.greenAccent,
                    fontWeight: FontWeight.w600,
                  ),
                )
                    : const Text(
                  "Online",
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.greenAccent,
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

          // Luxury composer panel
          _composerPanel(),

          // input area
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF101522).withOpacity(0.96),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 14,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Expanded(
                    child: Directionality(
                      textDirection: _dir(msgCtrl.text),
                      child: TextField(
                        controller: msgCtrl,
                        keyboardType: TextInputType.multiline,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.none,
                        enableSuggestions: true,
                        autocorrect: true,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          height: 1.35,
                          fontFamily: "Roboto",
                        ),
                        decoration: InputDecoration(
                          hintText:
                          _awaitingPrecheck ? "Checking..." : "Type a message...",
                          hintStyle: TextStyle(color: Colors.white.withOpacity(0.45)),
                          border: InputBorder.none,
                        ),
                        onChanged: (_) {
                          // لو المستخدم غير النص، نخفي panel القديم لأنه صار outdated
                          if (_showComposerPanel) {
                            setState(() => _showComposerPanel = false);
                          }
                          setState(() {});
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Send button (smart)
                  GestureDetector(
                    onTap: _awaitingPrecheck
                        ? null
                        : () {
                      final text = msgCtrl.text.trim();
                      if (text.isEmpty) return;
                      _startSendFlow(text);
                      HapticFeedback.selectionClick();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.all(8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _awaitingPrecheck
                              ? [Colors.grey, Colors.grey.shade700]
                              : [bubbleMe, bubbleMe.withOpacity(0.75)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black38,
                            blurRadius: 10,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: _awaitingPrecheck
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          valueColor:
                          AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                          : const Icon(Icons.send, color: Colors.white),
                    ),
                  ),
                ],
              ),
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