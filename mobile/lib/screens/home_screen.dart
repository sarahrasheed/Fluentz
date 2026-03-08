import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../widgets/profile_avatar_button.dart';
import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';
import '../widgets/auth_feedback.dart';
import '../services/connection_service.dart';
import 'user_profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.userId,
    this.userName,
  });

  final int userId;
  final String? userName;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const int _backendPort = 8000;

  bool _loading = true;
  List<Map<String, dynamic>> _matches = [];

  // ✅ profile fetched from DB
  bool _profileLoading = true;
  Map<String, dynamic>? _myProfile;

  // For button states
  final Set<String> _pendingIds = <String>{};
  final Set<String> _connectedIds = <String>{};

  late final ConnectionService _connectionService;

  String _baseUrl() {
    if (kIsWeb) return "http://127.0.0.1:$_backendPort";
    return "http://10.0.2.2:$_backendPort";
  }

  String _extractDetail(String body, {String fallback = "Something went wrong"}) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded["detail"] != null) {
        return decoded["detail"].toString();
      }
      if (decoded is Map && decoded["message"] != null) {
        return decoded["message"].toString();
      }
    } catch (_) {}
    return fallback;
  }

  @override
  void initState() {
    super.initState();

    _connectionService = ConnectionService(
      userId: widget.userId.toString().trim().toLowerCase(),
      userName: (widget.userName ?? "").trim(),
    );

    _connectionService.onConnectionAccepted = (payload) {
      final otherId = (payload["other_user_id"] ?? "").toString();
      if (otherId.isEmpty) return;

      if (!mounted) return;
      setState(() {
        _connectedIds.add(otherId);
        _pendingIds.remove(otherId);
      });
    };

    // load both
    _loadProfile();
    _loadMatches();
  }

  @override
  void dispose() {
    _connectionService.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() => _profileLoading = true);

    try {
      final url = Uri.parse("${_baseUrl()}/profile/${widget.userId}");
      final res = await http.get(url);

      if (!mounted) return;

      if (res.statusCode != 200) {
        setState(() => _profileLoading = false);
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      setState(() {
        _myProfile = data;
        _profileLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _profileLoading = false);
    }
  }

  Future<void> _loadMatches() async {
    setState(() => _loading = true);

    try {
      final url = Uri.parse("${_baseUrl()}/matching/recommend");
      final res = await http.post(
        url,
        headers: const {"Content-Type": "application/json"},
        body: jsonEncode({"user_id": widget.userId}),
      );

      if (!mounted) return;

      if (res.statusCode != 200) {
        showAuthError(
          context,
          _extractDetail(res.body, fallback: "Failed to load matches"),
        );
        setState(() => _loading = false);
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (data["recommended_matches"] as List?) ?? [];

      final me = widget.userId.toString();

      _matches = list
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .cast<Map<String, dynamic>>()
          .where((m) {
        final id = (m["id"] ?? m["_id"] ?? "").toString();
        if (id.isEmpty) return false;
        if (id == me) return false;
        if (_connectedIds.contains(id)) return false;
        return true;
      }).toList();

      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAuthError(context, "Cannot reach server. Make sure backend is running.");
    }
  }

  // Dialog: reasons to connect
  Future<List<String>?> _pickReasons() async {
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
            builder: (ctx, setStateSB) {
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
                        setStateSB(() {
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

  String _myLangPairLabel() {
    final p = _myProfile;
    if (p == null) return "— ↔ —";

    final langs = (p["languages"] is Map) ? (p["languages"] as Map) : {};
    final nativeList = (langs["native"] as List?) ?? [];
    final targetList = (langs["target"] as List?) ?? [];

    final nativeName = nativeList.isNotEmpty
        ? (nativeList.first["name"] ?? "Native").toString()
        : "Native";

    final targetName = targetList.isNotEmpty
        ? (targetList.first["name"] ?? "Target").toString()
        : "Target";

    return "$nativeName ↔ $targetName";
  }

  int _myDailyStreak() {
    final p = _myProfile;
    if (p == null) return 0;
    final v = p["daily_streak"];
    if (v is int) return v;
    return int.tryParse("$v") ?? 0;
  }

  String _myProfilePhotoUrl() {
    final p = _myProfile;
    if (p == null) return "";
    return (p["profile_photo_url"] ?? "").toString().trim();
  }

void _openMyProfile() {
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => UserProfileScreen(
      userId: widget.userId,
      initialUser: {
        "id": widget.userId,
        "name": widget.userName ?? "",
      },
      isMe: true, // ✅ show logout
    ),
  ),
);
}

void _openUserProfile(Map<String, dynamic> m) {
final otherId = int.parse((m["id"] ?? m["_id"]).toString());

Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => UserProfileScreen(
      userId: otherId,
      initialUser: m,
      isMe: false, // ✅ hide logout
    ),
  ),
);
}

  Widget _streakPill() {
    final streak = _myDailyStreak();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.90),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.local_fire_department_rounded, size: 18, color: FluentzColors.navy),
          const SizedBox(width: 6),
          Text(
            "$streak",
            style: const TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            "day",
            style: TextStyle(
              color: FluentzColors.navy.withOpacity(0.65),
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,

      // ✅ keep blobs visible behind navbar
      extendBodyBehindAppBar: true,

      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: FluentzColors.navy,
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset(
              "assets/images/fluentz_logo.png",
              height: 26,
              errorBuilder: (_, __, ___) => const SizedBox(width: 0, height: 0),
            ),
            const SizedBox(width: 8),
            const Text(
              "Fluentz",
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ],
        ),
        actions: [
          if (!_profileLoading) _streakPill(),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ProfileAvatarButton(
              imageUrl: _myProfilePhotoUrl().isEmpty ? null : _myProfilePhotoUrl(),
              onTap: _openMyProfile,
            ),
          ),
        ],
      ),

      body: Stack(
        children: [
          const BackgroundBlobs(),

          SafeArea(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: () async {
                      await _loadProfile();
                      await _loadMatches();
                    },
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                      children: [
                        Text(
                          widget.userName?.trim().isNotEmpty == true
                              ? "Welcome back, ${widget.userName!.trim()}"
                              : "Welcome back",
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: FluentzColors.navy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Find someone to practice with today.",
                          style: TextStyle(
                            color: FluentzColors.navy.withOpacity(0.65),
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 18),

                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                "Suggested for you",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: FluentzColors.navy,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
                              ),
                              child: Text(
                                _myLangPairLabel(), // ✅ from DB (profile endpoint)
                                style: TextStyle(
                                  color: FluentzColors.navy.withOpacity(0.75),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        if (_matches.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: Text(
                              "No suggestions yet.\nTry again later after more users join.",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: FluentzColors.navy.withOpacity(0.7),
                                fontWeight: FontWeight.w700,
                                height: 1.35,
                              ),
                            ),
                          )
                        else
                          ..._matches.map((m) {
                            final id = (m["id"] ?? m["_id"] ?? "").toString();
                            final pending = _pendingIds.contains(id);
                            final connected = _connectedIds.contains(id);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _SuggestedUserCard(
                                m: m,
                                pending: pending,
                                connected: connected,
                                onTap: () => _openUserProfile(m),
                                onConnect: () async {
                                  if (pending || connected) return;

                                  final reasons = await _pickReasons();
                                  if (reasons == null) return;

                                  final receiverId = id;
                                  final receiverName = (m["name"] ?? "Unknown").toString();
                                  final targetLang = (m["target_language"] ?? "english").toString();

                                  setState(() => _pendingIds.add(receiverId));

                                  try {
                                    await _connectionService.sendConnectionRequest(
                                      receiverId: receiverId,
                                      receiverName: receiverName,
                                      targetLanguage: targetLang,
                                      reasons: reasons,
                                    );

                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text("Request sent ✅")),
                                    );
                                  } catch (_) {
                                    if (!mounted) return;
                                    setState(() => _pendingIds.remove(receiverId));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text("Failed to send request")),
                                    );
                                  }
                                },
                              ),
                            );
                          }).toList(),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _SuggestedUserCard extends StatelessWidget {
  const _SuggestedUserCard({
    required this.m,
    required this.pending,
    required this.connected,
    required this.onTap,
    required this.onConnect,
  });

  final Map<String, dynamic> m;
  final bool pending;
  final bool connected;
  final VoidCallback onTap;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final name = (m["name"] ?? "Unknown").toString();
    final bio = (m["bio"] ?? "").toString().trim();

    final photoUrl =
        (m["photo"] ?? m["photo_url"] ?? m["profile_picture"] ?? m["image"] ?? "")
            .toString()
            .trim();

    final btnText = connected
        ? "Connected"
        : pending
            ? "Pending"
            : "Connect";

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
          boxShadow: [
            BoxShadow(
              color: FluentzColors.navy.withOpacity(0.05),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Avatar(photoUrl: photoUrl, fallback: name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: FluentzColors.navy,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: (pending || connected) ? null : onConnect,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: FluentzColors.navy,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: FluentzColors.navy.withOpacity(0.35),
                          disabledForegroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                        child: Text(btnText, style: const TextStyle(fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                  if (bio.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      bio,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: FluentzColors.navy.withOpacity(0.70),
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.photoUrl, required this.fallback});
  final String photoUrl;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    final initial =
        fallback.trim().isEmpty ? "?" : fallback.trim()[0].toUpperCase();

    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: FluentzColors.navy.withOpacity(0.08),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: photoUrl.isEmpty
            ? Center(
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: FluentzColors.navy,
                    fontSize: 18,
                  ),
                ),
              )
            : Image.network(
                photoUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Center(
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.navy,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}