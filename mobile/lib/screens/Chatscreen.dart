import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'miniBar.dart';
import 'UserCompareBlock.dart';
import 'MiniMetricRow.dart';
import 'PrimaryPillButton.dart';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile/utils/sfx.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'package:path_provider/path_provider.dart';
import 'package:web_socket_channel/io.dart';

import 'SessionReportScreen.dart';
import 'ErrItem.dart';
import 'InsightsSheet.dart';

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
  void Function(void Function())? _insightsSetModal;
  final TextEditingController msgCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Map<String, dynamic>? _myProgress;
  Map<String, dynamic>? _sessionFeedback;
  Map<String, dynamic>? _pairComparison;
  bool _insightsOpen = false;


  final Map<String, String> _explanationDrafts = {};
  final Map<String, String> _exampleDrafts = {};
  final Map<String, String> _peerHintDrafts = {};
  final Map<String, String> _retryDrafts = {};


  late final String _sessionId;
  bool _reportOpening = false;

  // Local counters (fallback if backend summary not available)
  int _hintsUsed = 0; // sender_request_hint
  int _senderFixTries = 0; // sender_fix_attempt
  int _receiverFixTries = 0; // receiver_fix_attempt
  int _retrySentences = 0; // submit_retry_sentence
  int _messagesSent = 0; // send_anyway
  int _grammarErr = 0;
  int _spellingErr = 0;
  int _punctuationErr = 0;
  int _wordChoiceErr = 0;
  int _totalErr = 0;

  Map<String, dynamic>? _sessionSummary; // filled when backend sends it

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

  // ===== Rating on exit (100 messages -> 5 stars) =====
  Completer<Map<String, dynamic>>? _canRateCompleter;
  Completer<Map<String, dynamic>>? _ratingCompleter;
  Completer<Map<String, dynamic>>? _sessionEndCompleter;
  bool _exiting = false;
  bool _sessionClosed = false;

  // ===== Colors =====
  final Color bg = FluentzColors.bgMain;
  final Color bubbleMe = FluentzColors.accent;
  final Color bubbleOther = FluentzColors.surface;

  @override
  void initState() {
    super.initState();

    _sessionId =
    "${widget.currentUserId}_${widget.receiverId}_${DateTime
        .now()
        .millisecondsSinceEpoch}";
    messages = List<Map<String, dynamic>>.from(widget.messages);

    channel = IOWebSocketChannel.connect(
      "ws://10.0.2.2:8000/ws?user_id=${widget.currentUserId}",
    );

    // ✅ Start a new analytics session on backend (optional)
    _send({
      "action": "start_session",
      "payload": {
        "session_id": _sessionId,
        "sender_id": widget.currentUserId,
        "receiver_id": widget.receiverId,
      }
    });

    _sub = channel.stream.listen((raw) {
      try {
        final data = raw is String ? jsonDecode(raw) : raw;
        final action = data["action"]?.toString() ?? "";
        final payload = data["payload"] ?? {};

        // ================== NEW: can_rate_result ==================
        if (action == "can_rate_result" && payload is Map) {
          final map = Map<String, dynamic>.from(payload);
          if (_canRateCompleter != null && !_canRateCompleter!.isCompleted) {
            _canRateCompleter!.complete(map);
          }
          return;
        }

        // ================== NEW: rating_result ==================
        if (action == "rating_result" && payload is Map) {
          final map = Map<String, dynamic>.from(payload);
          print("RATING_RESULT => $map"); // ✅ مهم جدًا
          if (_ratingCompleter != null && !_ratingCompleter!.isCompleted) {
            _ratingCompleter!.complete(map);
          }
          return;
        }

        // ================== NEW: session_ended (leave_session ack) ==================
        if (action == "session_ended" && payload is Map) {
          final map = Map<String, dynamic>.from(payload);
          if (_sessionEndCompleter != null && !_sessionEndCompleter!.isCompleted) {
            _sessionEndCompleter!.complete(map);
          }
          return;
        }

        // ================== PROGRESS UPDATE ==================
        if (action == "progress_update" && payload is Map) {
          setState(() {
            _myProgress = Map<String, dynamic>.from(payload);
          });
          return;
        }

        // ================== SESSION FEEDBACK (pair learning) ✅ NEW ==================
        if (action == "session_feedback" && payload is Map) {
          setState(() {

            _sessionFeedback = Map<String, dynamic>.from(payload);
          });
          if (!_insightsOpen && mounted) {
            _openInsightsSheet(autoOpen: true);
          }
          return;
        }

        // ================== PAIR COMPARISON (me vs all previous sessions) ✅ NEW ==================
        if (action == "pair_history_comparison" && payload is Map) {
          final map = Map<String, dynamic>.from(payload);
          print("✅ GOT pair_history_comparison => $payload");
          setState(() {
            _pairComparison = map;
          });

          // ✅ حدّث الـ bottom sheet لو مفتوح
          _insightsSetModal?.call(() {});
          return;
        }

        // ================== SESSION SUMMARY (after end_session) ✅ NEW ==================
        if (action == "session_summary" && payload is Map) {
          ();
          _sessionSummary = Map<String, dynamic>.from(payload);
          if (!_reportOpening && mounted) {
            _reportOpening = true;
            Navigator.of(context)
                .push(
              MaterialPageRoute(
                builder: (_) =>
                    SessionReportScreen(
                      receiverName: widget.receiverName,
                      sessionId: _sessionId,
                      summary: _buildFinalSummary(),
                    ),
              ),
            )
                .then((_) => _reportOpening = false);
          }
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
          final feedback = payload["feedback"]?.toString() ??
              "Please improve your explanation.";
          final score = payload["score"]?.toString() ?? "";
          final issues = (payload["issues"] ?? []) as List;

          _showLuxuryDialog(
            title: "✍️ Improve your explanation",
            message:
            "AI feedback${score.isNotEmpty
                ? ' (score: $score)'
                : ''}:\n$feedback${issues.isNotEmpty ? '\n\nIssues:\n- ' +
                issues.join('\n- ') : ''}",
            icon: Icons.auto_fix_high,
            gradient: const LinearGradient(
              colors: [FluentzColors.purple, FluentzColors.navy],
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


        // ================== TRY FORM RESULT (RECEIVER) ✅ NEW ==================
        if (action == "try_form_result" && payload is Map) {
          final ok = payload["ok"] == true;
          final feedback = payload["feedback"]?.toString() ??
              (ok ? "✅ Correct" : "❌ خطأ");
          _showLuxurySnack(feedback);
          HapticFeedback.selectionClick();
          return;
        }

        // ================== EXAMPLE REJECTED (SENDER) ✅ NEW ==================
        if (action == "example_rejected" && payload is Map) {
          final feedback = payload["feedback"]?.toString() ??
              "Example rejected.";
          _showLuxurySnack("⚠ $feedback");
          HapticFeedback.mediumImpact();
          return;
        }

        // ================== RETRY SENTENCE REJECTED (SENDER) ✅ NEW ==================
        if (action == "retry_sentence_rejected" && payload is Map) {
          final feedback = payload["feedback"]?.toString() ??
              "Retry sentence rejected.";
          _showLuxurySnack("⚠ $feedback");
          HapticFeedback.mediumImpact();
          return;
        }

        // ================== EXAMPLE RECEIVED (RECEIVER SIDE) ✅ NEW ==================
        if (action == "example_received" && payload is Map) {
          final msgId = payload["message_id"]?.toString() ?? "";
          final ruleType = payload["rule_type"]?.toString() ?? "grammar";
          final text = payload["text"]?.toString() ?? "";

          setState(() {
            final msg =
            messages.firstWhere((m) => m["_id"] == msgId, orElse: () => {});
            if (msg.isNotEmpty) {
              final list = (msg["rule_examples"] ?? []) as List;
              list.add({
                "rule_type": ruleType,
                "text": text,
                "created_at":
                payload["created_at"] ?? DateTime.now().toIso8601String(),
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
              msg["peer_hints_left"] =
                  payload["peer_hints_left"] ?? msg["peer_hints_left"];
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

          // Update local error counters (fallback)
          try {
            final err = (p["errors"] ?? {}) as dynamic;
            final g = (err["grammar"] ?? []) as List;
            final s = (err["spelling"] ?? []) as List;
            final pu = (err["punctuation"] ?? []) as List;
            final w = (err["word_choice"] ?? []) as List;
            _grammarErr += g.length;
            _spellingErr += s.length;
            _punctuationErr += pu.length;
            _wordChoiceErr += w.length;
            _totalErr += (g.length + s.length + pu.length + w.length);
          } catch (_) {}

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
                colors: [FluentzColors.lightBlue, FluentzColors.lightBlue],
              ),
            );
            HapticFeedback.mediumImpact();
          } else {
            _showLuxuryDialog(
              title: "❌ Incorrect",
              message:
              "Wrong fix.\n\n✅ Correct answer:\n${payload["correct"] ??
                  ""}\n\n${payload["reason"] ?? ""}",
              icon: Icons.cancel_outlined,
              gradient: const LinearGradient(
                colors: [FluentzColors.pink, FluentzColors.hotYellow],
              ),
            );
            HapticFeedback.heavyImpact();
          }
          return;
        }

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

  // =========================
  // ✅ Session end (leave)
  // =========================
  Future<void> EndSession() async {
    _sessionClosed = true;
    try {
      _sessionEndCompleter = Completer<Map<String, dynamic>>();
      _send({
        "action": "leave_session",
        "payload": {
          "session_id": _sessionId,
          "me": widget.currentUserId,
          "partner": widget.receiverId,
          "ended": true,
        }
      });

      // wait a bit for backend to mark ended (helps comparison + report consistency)
      await _sessionEndCompleter!.future.timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  @override
  void dispose() {
    // ✅ Safety: ensure session is closed even if user force-closes
    if (!_sessionClosed) {
      try {
        _send({
          "action": "leave_session",
          "payload": {
            "session_id": _sessionId,
            "me": widget.currentUserId,
            "partner": widget.receiverId,
            "ended": true,
          }
        });
      } catch (_) {}
    }

    _sub?.cancel();
    _scrollController.dispose();
    msgCtrl.dispose();
    try {
      channel.sink.close();
    } catch (_) {}
    super.dispose();
  }

  // =========================
  // ✅ Exit flow (Back) + rating gate
  // =========================
  Future<Map<String, dynamic>> _askCanRate() async {
    _canRateCompleter = Completer<Map<String, dynamic>>();

    _send({
      "action": "can_rate_check",
      "payload": {
        "user_id": widget.currentUserId,
        "session_id": _sessionId,
      }
    });

    try {
      return await _canRateCompleter!.future
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      return {"ok": false, "messages_written": 0, "needed": 100};
    }
  }

  Future<Map<String, dynamic>> _submitRatingAndWait(int stars) async {
    _ratingCompleter = Completer<Map<String, dynamic>>();

    _send({
      "action": "submit_rating",
      "payload": {
        "rater_id": widget.currentUserId,
        "ratee_id": widget.receiverId,
        "stars": stars,
        "session_id": _sessionId,
      }
    });

    try {
      return await _ratingCompleter!.future.timeout(const Duration(seconds: 3));
    } catch (_) {
      return {"ok": true};
    }
  }

  Future<int?> _showRatingSheet() async {
    int selected = 5;

    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.black.withOpacity(0.06)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.14),
                    blurRadius: 22,
                    offset: const Offset(0, 14),
                  )
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 46,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "قيّم ${widget.receiverName}",
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "هذا التقييم يساعدنا نحسّن التجربة ⭐",
                    style: TextStyle(
                      color: Colors.black.withOpacity(0.55),
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (i) {
                      final star = i + 1;
                      final on = star <= selected;
                      return IconButton(
                        onPressed: () => setModal(() => selected = star),
                        icon: Icon(
                          on
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 34,
                          color: on ? Colors.amber : Colors.black.withOpacity(
                              0.25),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: FluentzColors.purple,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                      ),
                      onPressed: () => Navigator.pop(ctx, selected),
                      child: const Text(
                        "تأكيد التقييم",
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, null),
                    child: Text(
                      "تخطي",
                      style: TextStyle(
                        color: Colors.black.withOpacity(0.55),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _exitChatFlow() async {
    if (_exiting) return;
    _exiting = true;

    // 1) end session
    await EndSession();

    // 2) check rating eligibility
    final can = await _askCanRate();
    final ok = can["ok"] == true;

    if (!mounted) {
      _exiting = false;
      return;
    }

    if (ok) {
      final stars = await _showRatingSheet();
      if (stars != null) {
        await _submitRatingAndWait(stars);
        if (mounted) _showLuxurySnack("✅ تم إرسال التقييم");
      }
    } else {
      final needed = can["needed"];
      if (needed != null) {
        final n = (needed is int) ? needed : int.tryParse(needed.toString()) ??
            0;
        if (n > 0 && mounted) {
          _showLuxurySnack("⭐ التقييم يفتح بعد 100 رسالة — باقي $n رسالة");
        }
      }
    }

    // 3) pop screen
    if (mounted) Navigator.pop(context);

    _exiting = false;
  }

  // =========================
  // ✅ Report helpers
  // =========================
  Map<String, dynamic> _buildFinalSummary() {
    final s = Map<String, dynamic>.from(_sessionSummary ?? {});
    s.putIfAbsent("session_id", () => _sessionId);
    s.putIfAbsent("messages_sent", () => _messagesSent);
    s.putIfAbsent("hints_used", () => _hintsUsed);
    s.putIfAbsent("sender_fix_tries", () => _senderFixTries);
    s.putIfAbsent("receiver_fix_tries", () => _receiverFixTries);
    s.putIfAbsent("retry_sentences", () => _retrySentences);

    // errors
    s.putIfAbsent("grammar_errors", () => _grammarErr);
    s.putIfAbsent("spelling_errors", () => _spellingErr);
    s.putIfAbsent("punctuation_errors", () => _punctuationErr);
    s.putIfAbsent("word_choice_errors", () => _wordChoiceErr);
    s.putIfAbsent("total_errors", () => _totalErr);

    s.putIfAbsent("ended_at", () => DateTime.now().toIso8601String());
    return s;
  }

  void _openReportNow() {
    if (_reportOpening) return;
    _reportOpening = true;
    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (_) =>
            SessionReportScreen(
              receiverName: widget.receiverName,
              sessionId: _sessionId,
              summary: _buildFinalSummary(),
            ),
      ),
    )
        .then((_) => _reportOpening = false);
  }

  void _endSessionAndOpenReport() {
    _sessionClosed = true;
    _send({
      "action": "end_session",
      "payload": {
        "session_id": _sessionId,
        "sender_id": widget.currentUserId,
        "receiver_id": widget.receiverId,
      }
    });

    _openReportNow();
  }

  // ================== SEND HELPERS ==================
  void _send(Map<String, dynamic> data) {
    // Auto-inject session_id into every payload (per-session analytics)
    final action = data["action"]?.toString() ?? "";
    final payload = data["payload"];
    if (payload is Map<String, dynamic>) {
      payload.putIfAbsent("session_id", () => _sessionId);
    } else if (payload is Map) {
      final p = Map<String, dynamic>.from(payload);
      p.putIfAbsent("session_id", () => _sessionId);
      data["payload"] = p;
    }

    print("📤 WS SEND => $action :: ${jsonEncode(data)}");

    // Local counters (fallback)
    switch (action) {
      case "sender_request_hint":
        _hintsUsed++;
        break;
      case "sender_fix_attempt":
        _senderFixTries++;
        break;
      case "receiver_fix_attempt":
        _receiverFixTries++;
        break;
      case "submit_retry_sentence":
        _retrySentences++;
        break;
      case "send_anyway":
        _messagesSent++;
        break;
    }

    channel.sink.add(jsonEncode(data));
  }

  void _startSendFlow(String text) {
    if (_awaitingPrecheck) return;
    _awaitingPrecheck = true;
    _senderAttemptsLeft = 2;

    setState(() {
      _showComposerPanel = false;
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
    final ctrl =
    TextEditingController(text: _retryDrafts[originalMessageId] ?? "");
    showDialog(
      context: context,
      builder: (_) =>
          Dialog(
            backgroundColor: FluentzColors.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                  "Try again (same rule)",
                  style: TextStyle(
                    color: FluentzColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctrl,
                  maxLines: 3,
                  style: const TextStyle(color: FluentzColors.navy),
                  decoration: InputDecoration(
                    hintText: "Write a new sentence using the same rule…",
                    hintStyle: const TextStyle(
                        color: FluentzColors.textSecondary),
                    filled: true,
                    fillColor: FluentzColors.surfaceAlt,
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
    final ctrl = TextEditingController(
        text: _explanationDrafts[messageId] ?? initialText);
    showDialog(
      context: context,
      builder: (_) =>
          Dialog(
            backgroundColor: FluentzColors.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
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
                  style: const TextStyle(color: FluentzColors.navy),
                  decoration: InputDecoration(
                    hintText: "Write a short explanation (1–2 lines)…",
                    hintStyle: const TextStyle(
                        color: FluentzColors.textSecondary),
                    filled: true,
                    fillColor: FluentzColors.surfaceAlt,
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
      builder: (_) =>
          Dialog(
            backgroundColor: FluentzColors.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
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
                  style: const TextStyle(color: FluentzColors.navy),
                  decoration: InputDecoration(
                    hintText: "Write a new sentence using the same rule…",
                    hintStyle: const TextStyle(
                        color: FluentzColors.textSecondary),
                    filled: true,
                    fillColor: FluentzColors.surfaceAlt,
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
  void _openPeerHintEditor(String messageId, int hintsLeft,
      {String initialText = ""}) {
    final ctrl =
    TextEditingController(text: _peerHintDrafts[messageId] ?? initialText);
    showDialog(
      context: context,
      builder: (_) =>
          Dialog(
            backgroundColor: FluentzColors.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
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
                  style: const TextStyle(color: FluentzColors.navy),
                  decoration: InputDecoration(
                    hintText: "Write a helpful hint without giving full answer…",
                    hintStyle: const TextStyle(
                        color: FluentzColors.textSecondary),
                    filled: true,
                    fillColor: FluentzColors.surfaceAlt,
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

                    _peerHintDrafts[messageId] = text;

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
        return FluentzColors.pink;
      case "spelling":
        return FluentzColors.hotYellow;
      case "punctuation":
        return FluentzColors.lightBlue;
      case "word_choice":
        return FluentzColors.purple;
      default:
        return FluentzColors.hotYellow;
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

  String _motivationFromComparison(int totalErrors, bool isRetryAttempt) {
    if (isRetryAttempt && totalErrors == 0) {
      return "🔥 ممتاز! محاولتك الجديدة بدون أخطاء — هذا تقدّم واضح.";
    }
    if (isRetryAttempt && totalErrors <= 2) {
      return "🚀 تقدّم رهيب! الأخطاء أقل من قبل — كمّل بنفس المستوى.";
    }
    if (totalErrors == 0) {
      return "✅ كتابة ممتازة! الرسالة واضحة وصحيحة.";
    }
    if (totalErrors <= 2) {
      return "✨ قريب جدًا من الكمال — تعديل بسيط وبتصير مثالية.";
    }
    return "💡 خطوة بخطوة… كل محاولة بتقوّي أسلوبك وتزيد دقّتك.";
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
            color: FluentzColors.textPrimary.withOpacity(
                count > 0 ? 0.95 : 0.55),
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
    final bool isRevealed = false;

    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: _showComposerPanel
          ? Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: FluentzColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: FluentzColors.border),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 18,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: (isRevealed
                        ? FluentzColors.success.withOpacity(0.14)
                        : FluentzColors.info.withOpacity(0.14)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.auto_fix_high,
                      color: FluentzColors.accent, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Found $total issue(s)",
                    style: const TextStyle(
                      color: FluentzColors.textPrimary,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: (isRevealed
                        ? FluentzColors.success.withOpacity(0.14)
                        : FluentzColors.info.withOpacity(0.14)),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    "Attempts: $attempts",
                    style: TextStyle(
                      color: attempts > 0
                          ? FluentzColors.textPrimary.withOpacity(0.92)
                          : FluentzColors.textSecondary.withOpacity(0.65),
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
                      color: FluentzColors.textSecondary.withOpacity(0.85),
                      size: 18),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chip(label: "Grammar", count: g, color: FluentzColors.pink),
                _chip(
                    label: "Spelling",
                    count: s,
                    color: FluentzColors.hotYellow),
                _chip(
                    label: "Punct",
                    count: p,
                    color: FluentzColors.lightBlue),
                _chip(label: "Word", count: w, color: FluentzColors.purple),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _senderSendAsIs,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      backgroundColor: FluentzColors.surfaceAlt,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                            color: Colors.white.withOpacity(0.08)),
                      ),
                    ),
                    child: Text(
                      "Send as-is",
                      style: TextStyle(
                        color: (isRevealed
                            ? FluentzColors.success
                            : FluentzColors.info),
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
          color: FluentzColors.surfaceAlt,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: FluentzColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: FluentzColors.textSecondary),
            const SizedBox(width: 6),
            Text(
              text,
              style: const TextStyle(
                color: FluentzColors.textPrimary,
                fontWeight: FontWeight.w900,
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
    final isCorrected = correctedText != null && correctedText
        .trim()
        .isNotEmpty;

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

    TextStyle normalStyle() =>
        TextStyle(
          color: Colors.black.withOpacity(0.86),
          fontSize: 16,
          height: 1.4,
          fontWeight: FontWeight.w600,
        );

    TextStyle highlightStyle(Map<String, dynamic> err) =>
        TextStyle(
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

    final List<InlineSpan> spans = [];

    final normErrors = errors
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .cast<Map<String, dynamic>>()
        .toList();

    final ranged = <Map<String, dynamic>>[];
    for (final e in normErrors) {
      final s = e["start"];
      final en = e["end"];
      final si = (s is int) ? s : int.tryParse(s?.toString() ?? "");
      final ei = (en is int) ? en : int.tryParse(en?.toString() ?? "");
      if (si != null && ei != null && si >= 0 && ei > si && ei <= text.length) {
        final copy = Map<String, dynamic>.from(e);
        copy["start"] = si;
        copy["end"] = ei;
        copy["span"] = (copy["span"] ?? "")
            .toString()
            .isNotEmpty
            ? copy["span"]
            : text.substring(si, ei);
        ranged.add(copy);
      }
    }

    if (ranged.isNotEmpty) {
      ranged.sort((a, b) {
        final sa = a["start"] as int;
        final sb = b["start"] as int;
        if (sa != sb) return sa.compareTo(sb);
        final ea = a["end"] as int;
        final eb = b["end"] as int;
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
              maxWidth: MediaQuery
                  .of(context)
                  .size
                  .width * 0.82,
            ),
            margin: const EdgeInsets.symmetric(vertical: 7, horizontal: 12),
            child: Column(
              crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (isRetryAttempt) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: FluentzColors.border),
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
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(22),
                      topRight: const Radius.circular(22),
                      bottomLeft:
                      isMe ? const Radius.circular(22) : const Radius.circular(
                          10),
                      bottomRight:
                      isMe ? const Radius.circular(10) : const Radius.circular(
                          22),
                    ),
                    border: Border.all(color: Colors.black.withOpacity(0.06)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 16,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Directionality(
                    textDirection: _dir(text),
                    child: RichText(text: TextSpan(children: spans)),
                  ),
                ),

                if (totalErrors > 0 && isLocked) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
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
                      if (isSenderHere && isMe && peerHintsLeft > 0)
                        _pillButton(
                          icon: Icons.lightbulb_outline,
                          text: "Ask partner hint ($peerHintsLeft)",
                          onTap: () {
                            _send({
                              "action": "ask_peer_hint",
                              "payload": {"message_id": msg["_id"]}
                            });
                            _showLuxurySnack(
                                "💬 Asking your partner for a hint…");
                          },
                        ),
                    ],
                  ),
                ],

                if (peerHints.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: FluentzColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: FluentzColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("💡 Hint",
                            style: TextStyle(
                                color: FluentzColors.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 12)),
                        const SizedBox(height: 6),
                        Text(
                          peerHints.last["text"]?.toString() ?? "",
                          style: TextStyle(
                              color: FluentzColors.textSecondary, height: 1.35),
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
                        padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: (isRevealed
                              ? FluentzColors.success.withOpacity(0.14)
                              : FluentzColors.info.withOpacity(0.14)),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: (isRevealed
                                ? FluentzColors.success.withOpacity(0.25)
                                : FluentzColors.info.withOpacity(0.25)),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified,
                                size: 14,
                                color: (isRevealed
                                    ? FluentzColors.success
                                    : FluentzColors.info)),
                            const SizedBox(width: 6),
                            Text(
                              "Revealed",
                              style: TextStyle(
                                color: FluentzColors.textPrimary.withOpacity(
                                    0.88),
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
                          color: Colors.black.withOpacity(0.45),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    ]
                  ],
                ),

                if (isRevealed && isCorrected) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: FluentzColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: FluentzColors.accent.withOpacity(0.28)),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 14,
                          offset: Offset(0, 7),
                        )
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.auto_fix_high,
                                size: 18, color: FluentzColors.accent),
                            const SizedBox(width: 8),
                            Text(
                              "Corrected Message",
                              style: TextStyle(
                                color: FluentzColors.textPrimary,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: FluentzColors.success.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color:
                                    FluentzColors.success.withOpacity(0.25)),
                              ),
                              child: Text(
                                "Improved",
                                style: TextStyle(
                                  color: FluentzColors.success,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            )
                          ],
                        ),
                        const SizedBox(height: 8),
                        Directionality(
                          textDirection: _dir(correctedText!),
                          child: Text(
                            correctedText!,
                            style: TextStyle(
                              color: FluentzColors.textPrimary,
                              fontSize: 14.5,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: FluentzColors.info.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: FluentzColors.info.withOpacity(0.18)),
                          ),
                          child: Text(
                            _motivationFromComparison(
                                totalErrors, isRetryAttempt),
                            style: TextStyle(
                              color: FluentzColors.textSecondary,
                              fontSize: 12.5,
                              height: 1.25,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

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

                if (explanation != null && explanation
                    .trim()
                    .isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: FluentzColors.border),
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
                            color: FluentzColors.textPrimary.withOpacity(0.88),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (ruleExamples.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: FluentzColors.border),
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
                            color: FluentzColors.textPrimary.withOpacity(0.88),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (aiReview is Map) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: FluentzColors.border),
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
                          "Score: ${(aiReview["score"] ?? "")
                              .toString()}\n${(aiReview["feedback"] ?? "")
                              .toString()}",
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
      builder: (_) =>
          Container(
            decoration: BoxDecoration(
              color: bg.withOpacity(0.96),
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(22)),
              border: Border.all(color: FluentzColors.border),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black12,
                    blurRadius: 12,
                    offset: Offset(2, 2)),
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
      leading: Icon(icon, color: FluentzColors.textPrimary),
      title: Text(
        text,
        style: const TextStyle(
            color: FluentzColors.navy, fontWeight: FontWeight.w600),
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
                      LinearGradient(colors: [
                        FluentzColors.lightBlue,
                        FluentzColors.purple
                      ]),
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: const [
                    BoxShadow(
                        color: Colors.black12,
                        blurRadius: 14,
                        offset: Offset(3, 6)),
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
                      style:
                      const TextStyle(color: Colors.white70, fontSize: 15),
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
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold),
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
        backgroundColor: FluentzColors.surface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Row(
          children: [
            const Icon(Icons.lightbulb_outline, color: FluentzColors.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message,
                  style: const TextStyle(
                      color: FluentzColors.textPrimary,
                      fontWeight: FontWeight.w600)),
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

    if (isSender && hintsLeft > 0) {
      _send({
        "action": "sender_request_hint",
        "payload": {"message_id": msg["_id"]}
      });
      HapticFeedback.lightImpact();
      return;
    }

    if (learningState == "revealed") {
      _showCorrection(err);
      HapticFeedback.selectionClick();
      return;
    }

    if (!isReceiver) return;

    _showLuxuryDialog(
      title: "Fix the sentence?",
      message:
      "One try only. If you don't know, AI will reveal the correction for both.",
      icon: Icons.edit_outlined,
      gradient: const LinearGradient(
        colors: [FluentzColors.purple, FluentzColors.purple],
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
            _openReceiverTryForm(msg);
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
      builder: (_) =>
          Dialog(
            backgroundColor: FluentzColors.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                  "Fix the sentence (1 try)",
                  style: TextStyle(
                      color: FluentzColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900),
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
                      color: FluentzColors.textPrimary,
                      fontSize: 16,
                      height: 1.4,
                      fontFamily: "Roboto",
                    ),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: FluentzColors.surfaceAlt,
                      hintText: "Fix the sentence…",
                      hintStyle: const TextStyle(
                          color: FluentzColors.textSecondary),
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
                    padding:
                    const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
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
                  child: const Text("Submit",
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                )
              ]),
            ),
          ),
    );

  }

  void _openReceiverTryForm(Map<String, dynamic> msg) {
    final wrongCtl = TextEditingController();
    final correctCtl = TextEditingController();
    final reasonCtl = TextEditingController();

    showDialog(
      context: context,
      builder: (_) =>
          Dialog(
            backgroundColor: FluentzColors.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                  "Try (confirm the correction)",
                  style: TextStyle(
                    color: FluentzColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: wrongCtl,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: FluentzColors.surfaceAlt,
                    labelText: "Wrong Word",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: correctCtl,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: FluentzColors.surfaceAlt,
                    labelText: "Correct Word",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: FluentzColors.surfaceAlt,
                    labelText: "Reason",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 30, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    backgroundColor: bubbleMe,
                    elevation: 0,
                  ),
                  onPressed: () {
                    _send({
                      "action": "receiver_try_form_submit",
                      "payload": {
                        "message_id": msg["_id"],
                        "wrong_word": wrongCtl.text.trim(),
                        "correct_word": correctCtl.text.trim(),
                        "reason": reasonCtl.text.trim(),
                      }
                    });
                    Navigator.pop(context);
                    HapticFeedback.selectionClick();
                  },
                  child: const Text(
                    "Submit",
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800),
                  ),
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
      "❌ ${err["word"] ?? "—"}\n✅ ${err["replacement"] ??
          "—"}\n\nℹ ${err["message"] ?? "No explanation"}",
      icon: Icons.rule,
      gradient: const LinearGradient(
          colors: [FluentzColors.lightBlue, FluentzColors.lightBlue]),
    );
  }

  // ================== INSIGHTS UI/UX (non-intrusive) ✅ NEW ==================
  Future<void> _requestPairComparison() async {
    print("🚀 COMPARE CLICKED");

    _send({
      "action": "compare_pair_history",
      "payload": {
        "me": widget.currentUserId,
        "partner": widget.receiverId,
        "base_session_id": _sessionId,
      }
    });
  }

  void _openInsightsSheet({required bool autoOpen}) {
    if (_insightsOpen || !mounted) return;
    _insightsOpen = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            _insightsSetModal = setModal; // ✅ خزّنها
            return InsightsSheet(
              myUserId: widget.currentUserId,
              receiverName: widget.receiverName,
              onCompare: _requestPairComparison,
              sessionFeedback: _sessionFeedback,
              pairComparison: _pairComparison,
            );
          },
        );
      },
    ).whenComplete(() {
      _insightsSetModal = null; // ✅ نظّف
      _insightsOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        await _exitChatFlow();
        return false; // we pop manually
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: Colors.black.withOpacity(0.85)),
            onPressed: () async {
              await _exitChatFlow();
            },
          ),
          actions: [
            IconButton(
              tooltip: "Report",
              onPressed: _endSessionAndOpenReport,
              icon: Icon(Icons.assessment_outlined,
                  color: Colors.black.withOpacity(0.85)),
            ),
            IconButton(
              tooltip: "Insights",
              onPressed: () => _openInsightsSheet(autoOpen: false),
              icon: Icon(Icons.insights_outlined,
                  color: Colors.black.withOpacity(0.85)),
            ),
            const SizedBox(width: 6),
          ],
          title: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [
                      FluentzColors.purple.withOpacity(0.90),
                      FluentzColors.lightBlue.withOpacity(0.85),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.12),
                      blurRadius: 14,
                      offset: const Offset(0, 8),
                    )
                  ],
                ),
                child: Center(
                  child: Text(
                    widget.receiverName.isNotEmpty
                        ? widget.receiverName[0].toUpperCase()
                        : "?",
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.receiverName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.black.withOpacity(0.88),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _myProgress != null
                          ? "Level ${_myProgress!["level"]} · XP ${_myProgress!["xp"]}"
                          : "Online",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.black.withOpacity(0.55),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                FluentzColors.lightYellow,
                Colors.white,
              ],
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: messages.length,
                  itemBuilder: (_, i) => _messageBubble(messages[i]),
                ),
              ),
              _composerPanel(),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: Colors.black.withOpacity(0.06)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.07),
                        blurRadius: 18,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: msgCtrl,
                          minLines: 1,
                          maxLines: 5,
                          keyboardType: TextInputType.multiline,
                          style: TextStyle(
                            color: Colors.black.withOpacity(0.86),
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText:
                            _awaitingPrecheck
                                ? "Checking..."
                                : "Type a message…",
                            hintStyle:
                            TextStyle(color: Colors.black.withOpacity(0.40)),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: _awaitingPrecheck
                            ? null
                            : () {
                          final text = msgCtrl.text.trim();
                          if (text.isEmpty) return;
                          _startSendFlow(text);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: LinearGradient(
                              colors: _awaitingPrecheck
                                  ? [Colors.grey, Colors.grey.shade700]
                                  : [
                                FluentzColors.purple,
                                FluentzColors.lightBlue
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.12),
                                blurRadius: 14,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Center(
                            child: _awaitingPrecheck
                                ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                                : const Icon(Icons.send, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextDirection _dir(String text) {
    final rtl = RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]');
    return rtl.hasMatch(text) ? TextDirection.rtl : TextDirection.ltr;
  }
}
