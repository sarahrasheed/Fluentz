import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'incoming_requests_screen.dart';
import '../services/connection_service.dart';
import '../theme/fluentz_colors.dart';
import '../widgets/auth_feedback.dart';
import 'chat.dart';
import 'fluentz_bottom_nav.dart';

class NotificationItem {
  final String type;
  final Map<String, dynamic> data;
  NotificationItem({required this.type, required this.data});
}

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
      final otherId = payload["other_user_id"].toString();
      final otherName = payload["other_user_name"] ?? "";

      _showSnack("You are now connected with $otherName");

      setState(() {
        _matches.removeWhere((m) => m["id"].toString() == otherId);
        print(_matches);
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

        return id != connectedUserId &&        // ما يطلع المستخدم نفسه
            !_connectedIds.contains(id) && // ما يطلع Connected
            !_pendingIds.contains(id);     // ما يطلع Pending
      })
          .toList();


      print(_matches);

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
                await _connectionService.sendConnectionRequest(
                  receiverId: rid,
                  receiverName: rname,
                  targetLanguage: lang,
                );

                setState(() {
                  _matches.removeWhere((m) => m["id"].toString() == rid);
                  _pendingIds.add(rid);
                });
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
                builder: (_) => ChatScreen(currentUserId: connectedUserId,),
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
                  await widget.onConnect(
                    widget.m["id"].toString(),
                    widget.m["name"],
                    widget.m["target_language"] ?? "english",
                  );
                  setState(() {
                    _loading = false;
                    _sent = true;
                  });
                },
                child: Text(_sent ? "Requested" : "Connect"),
              ),
            ],
          ),
          Text("Age: $age"),
          Text("Score: $score"),
        ],
      ),
    );
  }
}
