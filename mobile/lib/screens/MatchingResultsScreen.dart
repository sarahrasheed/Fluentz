import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'daily_challenge_screen.dart';
import 'incoming_requests_screen.dart';
import '../services/connection_service.dart';
import '../theme/fluentz_colors.dart';
import '../widgets/auth_feedback.dart';
import 'chat.dart';
import 'fluentz_bottom_nav.dart';
import 'package:provider/provider.dart';

import '/providers/daily_challenge_provider.dart';

class MatchingResultsScreen extends StatefulWidget {
  final String userId;
  final String userName;

  const MatchingResultsScreen({
    super.key,
    required this.userId,
    required this.userName,
  });

  @override
  State<MatchingResultsScreen> createState() => _MatchingResultsScreenState();
}

class _MatchingResultsScreenState extends State<MatchingResultsScreen> {
  static const int _backendPort = 8000;
  final String httpBase = "http://10.0.2.2:$_backendPort";

  late Set<String> _connectedIds;
  late Set<String> _pendingIds;

  bool _loading = true;
  List<Map<String, dynamic>> _matches = [];

  late ConnectionService _connectionService;

  late final String connectedUserId;
  late final String nameSender;

  @override
  void initState() {
    super.initState();

    _connectedIds = <String>{};
    _pendingIds = <String>{};

    connectedUserId = widget.userId.trim().toLowerCase();
    nameSender = widget.userName.trim();

    _connectionService = ConnectionService(
      userId: connectedUserId,
      userName: nameSender,
    );

    _connectionService.onIncomingRequest = (payload) {
      final sender = payload['sender_name'] ?? payload['sender_id'];
      _showSnack("Incoming request from $sender");
    };

    _connectionService.onConnectionAccepted = (payload) {
      final otherId = (payload["other_user_id"] ?? payload["other_user_id".toString()] ?? "").toString();
      final otherName = (payload["other_user_name"] ?? "").toString();

      if (otherId.isEmpty) return;

      _showSnack("You are now connected with $otherName");

      setState(() {
        _matches.removeWhere((m) => m["id"].toString() == otherId);
        _connectedIds.add(otherId);
        _pendingIds.remove(otherId);
      });
    };

    _loadMatches();
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _connectionService.dispose();
    super.dispose();
  }

  // ================= Reasons Dialog =================
  Future<List<String>?> _pickReasons(BuildContext context) async {
    final options = <String>[
      "Practice conversation",
      "Improve grammar together",
      "Learn vocabulary",
      "Pronunciation / speaking",
      "Make new friends",
    ];

    final selected = <String>{};

    return showDialog<List<String>>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text("Why do you want to connect?"),
          content: StatefulBuilder(
            builder: (ctx, setState) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: options.map((opt) {
                    final checked = selected.contains(opt);
                    return CheckboxListTile(
                      value: checked,
                      title: Text(opt),
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            selected.add(opt);
                          } else {
                            selected.remove(opt);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                if (selected.isEmpty) return;
                Navigator.pop(ctx, selected.toList());
              },
              child: const Text("Send"),
            ),
          ],
        );
      },
    );
  }

  // ================= Matching =================
  Future<void> _loadMatches() async {
    setState(() => _loading = true);
    try {
      final res = await http.post(
        Uri.parse("$httpBase/matching/recommend"),
        headers: const {"Content-Type": "application/json"},
        body: jsonEncode({"user_id": connectedUserId}),
      );

      if (res.statusCode != 200) {
        showAuthError(context, "Failed to load matches");
        setState(() => _loading = false);
        return;
      }

      final data = jsonDecode(res.body);
      final list = (data["recommended_matches"] as List?) ?? [];

      _matches = list
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .cast<Map<String, dynamic>>()
          .where((m) {
        final id = m["id"].toString();
        return id != connectedUserId && !_connectedIds.contains(id) && !_pendingIds.contains(id);
      })
          .toList();

      setState(() => _loading = false);
    } catch (_) {
      setState(() => _loading = false);
      showAuthError(context, "Cannot reach server");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      appBar: AppBar(
        backgroundColor: FluentzColors.lightYellow,
        foregroundColor: FluentzColors.navy,
        elevation: 0,
        title: const Text("Your Matches", style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadMatches),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _matches.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final m = _matches[i];
          return _MatchCard(
            m: m,
            onConnect: (rid, rname, lang) async {

              final reasons = await _pickReasons(context);
              if (reasons == null) return; // cancel

              await _connectionService.sendConnectionRequest(
                receiverId: rid,
                receiverName: rname,
                targetLanguage: lang,
                reasons: reasons,
              );

              setState(() {
                _matches.removeWhere((mm) => mm["id"].toString() == rid);
                _pendingIds.add(rid);
              });

              _showSnack("Request sent ✅");
            },
          );
        },
      ),
      bottomNavigationBar: FluentzBottomNav(
        currentIndex: 0,
        onTap: (i) {
          if (i == 0) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => IncomingRequestsScreen(
                  userId: connectedUserId,
                  userName: widget.userName.trim(),
                ),
              ),
            );
          } else if (i == 1) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(currentUserId: connectedUserId),
              ),
            );
          } else if (i == 2) {
            final uid = connectedUserId;

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChangeNotifierProvider(
                  create: (_) => DailyChallengeProvider(userId: uid)..loadChallenge(),
                  child: const DailyChallengeScreen(),
                ),
              ),
            );
          }
        },
      ),
    );
  }
}

// ================= Match Card =================

class _MatchCard extends StatefulWidget {
  final Map<String, dynamic> m;
  final Future<void> Function(String id, String name, String lang) onConnect;

  const _MatchCard({required this.m, required this.onConnect});

  @override
  State<_MatchCard> createState() => _MatchCardState();
}

class _MatchCardState extends State<_MatchCard> {
  bool _loading = false;
  bool _sent = false;

  @override
  Widget build(BuildContext context) {
    final name = widget.m["name"] ?? "Unknown";
    final age = widget.m["age"] ?? "—";
    final score = widget.m["score"] ?? "0";

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              ElevatedButton(
                onPressed: _loading || _sent
                    ? null
                    : () async {
                  setState(() => _loading = true);
                  try {
                    await widget.onConnect(
                      widget.m["id"].toString(),
                      (widget.m["name"] ?? "Unknown").toString(),
                      (widget.m["target_language"] ?? "english").toString(),
                    );
                    setState(() => _sent = true);
                  } catch (_) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Failed to send request")),
                    );
                  } finally {
                    setState(() => _loading = false);
                  }
                },
                child: Text(_sent ? "Requested" : "Connect"),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text("Age: $age"),
          Text("Score: $score"),
        ],
      ),
    );
  }
}
