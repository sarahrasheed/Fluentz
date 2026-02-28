import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';
import '../widgets/auth_feedback.dart';
import 'user_profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.userId});
  final int userId;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const int _backendPort = 8000;

  bool _loading = true;
  String? _error;

  // Matches from backend -> normalized for UI
  List<Map<String, dynamic>> _suggested = [];

  // After clicking connect, mark as pending
  final Set<String> _pending = {};

  // For now, we use static native/target shown in the header & for connection_request target_language.
  // Later we will load them from profile.
  final String _nativeLang = "Arabic";
  final String _targetLang = "English";

  String _baseUrl() {
    if (kIsWeb) return "http://127.0.0.1:$_backendPort";
    return "http://10.0.2.2:$_backendPort";
  }

  String _extractDetail(String body, {String fallback = "Something went wrong"}) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded["detail"] != null) return decoded["detail"].toString();
      if (decoded is Map && decoded["message"] != null) return decoded["message"].toString();
      if (decoded is Map && decoded["msg"] != null) return decoded["msg"].toString();
    } catch (_) {}
    return fallback;
  }

  @override
  void initState() {
    super.initState();
    _loadMatches();
  }

  Future<void> _loadMatches() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final url = Uri.parse("${_baseUrl()}/matching/recommend");
      final res = await http.post(
        url,
        headers: const {"Content-Type": "application/json"},
        body: jsonEncode({"user_id": widget.userId}),
      );

      if (!mounted) return;

      if (res.statusCode != 200) {
        setState(() {
          _loading = false;
          _error = _extractDetail(res.body, fallback: "Failed to load matches");
        });
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (data["recommended_matches"] as List?) ?? [];

      // Backend returns:
      // {id, name, age, interests, score, profile_picture}
      // We'll normalize to UI fields we use.
      final normalized = list.whereType<Map>().map((raw) {
        final m = raw.map((k, v) => MapEntry(k.toString(), v));

        final interests = (m["interests"] is List) ? (m["interests"] as List) : [];
        final bio = interests.isNotEmpty ? interests.join(", ") : "";

        return <String, dynamic>{
          "id": (m["id"] ?? "").toString(),
          "name": (m["name"] ?? "Unknown").toString(),
          "photo_url": (m["profile_picture"] ?? "").toString(),
          "bio": bio, // we use shared interests as a temporary bio
          "fluent_languages": const <String>[], // not provided by backend yet
          "target_level": "—", // not provided by backend yet
          "reviews_count": 0, // not provided by backend yet
          "rating": 0.0, // not provided by backend yet
          "score": m["score"], // keep if you want later
        };
      }).toList();

      setState(() {
        _suggested = normalized;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = "Cannot reach server. Make sure backend is running.";
      });
    }
  }

  Future<void> _sendConnectionRequest(Map<String, dynamic> u) async {
    final receiverId = (u["id"] ?? "").toString();
    final receiverName = (u["name"] ?? "Unknown").toString();

    if (receiverId.isEmpty) return;

    // Immediately show pending in UI (optimistic)
    setState(() => _pending.add(receiverId));

    try {
      final url = Uri.parse("${_baseUrl()}/connection_request");

      final payload = {
        "sender_id": widget.userId.toString(),
        "receiver_id": receiverId,
        "target_language": _targetLang.toLowerCase(),
        "sender_name": "User ${widget.userId}", // temporary until we load real name
        "receiver_name": receiverName,
        "reasons": [], // optional
      };

      final res = await http.post(
        url,
        headers: const {"Content-Type": "application/json"},
        body: jsonEncode(payload),
      );

      if (!mounted) return;

      // 201 = sent
      // 200 can happen if "Already requested"
      if (res.statusCode == 201 || res.statusCode == 200) {
        // keep pending
        return;
      }

      // If failed, revert pending and show error
      setState(() => _pending.remove(receiverId));
      showAuthError(context, _extractDetail(res.body, fallback: "Failed to send request"));
    } catch (_) {
      if (!mounted) return;
      setState(() => _pending.remove(receiverId));
      showAuthError(context, "Cannot reach server. Make sure backend is running.");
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
        title: Row(
          children: [
            Image.asset(
              "assets/images/fluentz_logo.png",
              width: 26,
              height: 26,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            const Text("Fluentz", style: TextStyle(fontWeight: FontWeight.w900)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _loadMatches,
          ),
          IconButton(
            tooltip: "My Profile",
            icon: const Icon(Icons.person_outline),
            onPressed: () {
              // TODO: open current user's profile screen later
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          const BackgroundBlobs(),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: FluentzColors.navy.withOpacity(0.75),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          else
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const _WelcomeHeader(),
                const SizedBox(height: 14),
                const _StatsRow(),
                const SizedBox(height: 22),

                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        "Suggested for you",
                        style: TextStyle(
                          color: FluentzColors.navy,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    _LangDirectionChip(
                      nativeLang: _nativeLang,
                      targetLang: _targetLang,
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (_suggested.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 30),
                    child: Text(
                      "No matches found yet.\n(Usually means no users satisfy the language condition.)",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: FluentzColors.navy.withOpacity(0.75),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),

                ..._suggested.map((u) {
                  final id = (u["id"] ?? "").toString();
                  final isPending = _pending.contains(id);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SuggestedUserCard(
                      user: u,
                      pending: isPending,
                      onConnect: () => _sendConnectionRequest(u),
                      onOpenProfile: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => UserProfileScreen(user: u)),
                        );
                      },
                    ),
                  );
                }),
              ],
            ),
        ],
      ),
    );
  }
}

class _WelcomeHeader extends StatelessWidget {
  const _WelcomeHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Welcome back",
          style: TextStyle(
            color: FluentzColors.navy.withOpacity(0.9),
            fontWeight: FontWeight.w900,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "Let’s keep your progress going today.",
          style: TextStyle(
            color: FluentzColors.navy.withOpacity(0.65),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        Expanded(child: _StatCard(label: "Streak", value: "0 days")),
        SizedBox(width: 10),
        Expanded(child: _StatCard(label: "XP", value: "0")),
        SizedBox(width: 10),
        Expanded(child: _StatCard(label: "Level", value: "A1")),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: FluentzColors.navy.withOpacity(0.65),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }
}

class _LangDirectionChip extends StatelessWidget {
  const _LangDirectionChip({required this.nativeLang, required this.targetLang});
  final String nativeLang;
  final String targetLang;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
      ),
      child: Text(
        "$nativeLang ⇄ $targetLang",
        style: TextStyle(
          color: FluentzColors.navy.withOpacity(0.8),
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class SuggestedUserCard extends StatelessWidget {
  const SuggestedUserCard({
    super.key,
    required this.user,
    required this.pending,
    required this.onConnect,
    required this.onOpenProfile,
  });

  final Map<String, dynamic> user;
  final bool pending;
  final VoidCallback onConnect;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final name = (user["name"] ?? "Unknown").toString();
    final bio = (user["bio"] ?? "").toString().trim();

    final rating = (user["rating"] ?? 0.0).toDouble();
    final reviews = (user["reviews_count"] ?? 0).toString();
    final targetLevel = (user["target_level"] ?? "—").toString();

    final fluent = (user["fluent_languages"] is List)
        ? (user["fluent_languages"] as List).map((e) => e.toString()).toList()
        : <String>[];

    final photoUrl = (user["photo_url"] ?? "").toString();
    final hasPhoto = photoUrl.isNotEmpty && photoUrl != "null";

    return InkWell(
      onTap: onOpenProfile,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.98),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: FluentzColors.navy.withOpacity(0.06)),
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
            CircleAvatar(
              radius: 28,
              backgroundColor: FluentzColors.navy.withOpacity(0.08),
              backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
              child: hasPhoto
                  ? null
                  : const Icon(Icons.person, color: FluentzColors.navy, size: 28),
            ),
            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: FluentzColors.navy,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),

                  if (bio.isNotEmpty)
                    Text(
                      bio,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: FluentzColors.navy.withOpacity(0.75),
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                  if (bio.isNotEmpty) const SizedBox(height: 10),

                  if (fluent.isNotEmpty)
                    Text(
                      "Fluent in: ${fluent.join(", ")}",
                      style: TextStyle(
                        color: FluentzColors.navy.withOpacity(0.7),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),

                  if (fluent.isNotEmpty) const SizedBox(height: 4),

                  Text(
                    "Target level: $targetLevel",
                    style: TextStyle(
                      color: FluentzColors.navy.withOpacity(0.7),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ElevatedButton(
                  onPressed: pending ? null : onConnect,
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: pending ? Colors.grey.shade300 : FluentzColors.navy,
                    foregroundColor: pending ? Colors.grey.shade600 : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    minimumSize: const Size(0, 36),
                  ),
                  child: Text(
                    pending ? "Pending" : "Connect",
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 10),
                _StarRating(rating: rating),
                const SizedBox(height: 4),
                Text(
                  "($reviews reviews)",
                  style: TextStyle(
                    color: FluentzColors.navy.withOpacity(0.6),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StarRating extends StatelessWidget {
  const _StarRating({required this.rating});
  final double rating;

  @override
  Widget build(BuildContext context) {
    final r = rating.clamp(0.0, 5.0);
    final fullStars = r.floor();
    final hasHalf = (r - fullStars) >= 0.5;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        if (index < fullStars) {
          return const Icon(Icons.star, size: 14, color: Color(0xFFFFC107));
        } else if (index == fullStars && hasHalf) {
          return const Icon(Icons.star_half, size: 14, color: Color(0xFFFFC107));
        } else {
          return const Icon(Icons.star_border, size: 14, color: Color(0xFFFFC107));
        }
      }),
    );
  }
}