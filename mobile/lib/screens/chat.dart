import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'Chatscreen.dart';
import '../theme/fluentz_colors.dart';

// ====================
// Model
// ====================
class Connection {
  final String userId;
  final String userName;

  Connection({
    required this.userId,
    required this.userName,
  });

  factory Connection.fromJson(Map<String, dynamic> json) {
    return Connection(
      userId: json["user_id"],
      userName: json["user_name"],
    );
  }
}

// ====================
// Screen
// ====================
class ChatScreen extends StatefulWidget {
  final String currentUserId;
  const ChatScreen({super.key, required this.currentUserId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final String httpBase = "http://10.0.2.2:8000";
  bool _loading = true;
  List<Connection> _connections = [];

  @override
  void initState() {
    super.initState();
    _loadConnections();
  }

  Future<void> _loadConnections() async {
    try {
      final res = await http.get(
        Uri.parse("$httpBase/user_connections/${widget.currentUserId}"),
      );
      final data = jsonDecode(res.body) as List;
      _connections = data.map((e) => Connection.fromJson(e)).toList();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.navy,

      // ====================
      // AppBar
      // ====================
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Text(
              "CONNECTION LIST",
              style: TextStyle(
                color: FluentzColors.hotYellow,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 90,
              height: 3,
              decoration: BoxDecoration(
                color: FluentzColors.lightBlue,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ],
        ),
      ),

      body: _loading
          ? const Center(
        child: CircularProgressIndicator(color: Colors.white),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(18),
        itemCount: _connections.length,
        itemBuilder: (_, i) {
          final c = _connections[i];
          return _ConnectionCard(
            name: c.userName,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ChatDetailScreen(
                        currentUserId: widget.currentUserId,
                        receiverId: c.userId,
                        receiverName: c.userName,
                        messages: [],
                      ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
class _ConnectionCard extends StatelessWidget {
  final String name;
  final VoidCallback onTap;

  const _ConnectionCard({
    required this.name,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withOpacity(0.10),
                    Colors.white.withOpacity(0.04),
                  ],
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Colors.white.withOpacity(0.12),
                ),
              ),
              child: Row(
                children: [
                  // Avatar
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: FluentzColors.lightBlue,
                        child: Text(
                          name[0].toUpperCase(),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 2,
                        right: 2,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: FluentzColors.hotYellow,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: FluentzColors.navy,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(width: 14),

                  // Name + subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Last message preview goes here...",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.6),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Time + unread
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        "12:45",
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.5),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: FluentzColors.pink,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          "2",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
