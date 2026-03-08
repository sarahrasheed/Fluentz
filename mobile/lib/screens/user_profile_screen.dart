import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';
import '../widgets/auth_feedback.dart';
import 'login_screen.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({
    super.key,
    required this.userId,
    this.initialUser,
    required this.isMe, // ✅ NEW
  });

  final int userId;
  final Map<String, dynamic>? initialUser;
  final bool isMe;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  static const int _backendPort = 8000;

  bool _loading = true;
  Map<String, dynamic> _u = {};

  String _baseUrl() {
    if (kIsWeb) return "http://127.0.0.1:$_backendPort";
    return "http://10.0.2.2:$_backendPort";
  }

  String _absPhotoUrl(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return "";
    if (s.startsWith("http://") || s.startsWith("https://")) return s;
    return "${_baseUrl()}$s";
  }

  @override
  void initState() {
    super.initState();
    _u = widget.initialUser ?? {};
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final url = Uri.parse("${_baseUrl()}/profile/${widget.userId}");
      final res = await http.get(url);

      if (!mounted) return;

      if (res.statusCode != 200) {
        showAuthError(context, "Failed to load profile: ${res.body}");
        setState(() => _loading = false);
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      setState(() {
        _u = data;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAuthError(context, "Cannot reach server. Make sure backend is running.");
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Logout?"),
        content: const Text("You will be signed out from this device."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Logout"),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } catch (_) {}

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  List<Map<String, dynamic>> _langs(String key) {
    final m = _u["languages"];
    if (m is Map && m[key] is List) {
      return (m[key] as List)
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .cast<Map<String, dynamic>>()
          .toList();
    }
    return [];
  }

  List<Map<String, dynamic>> _interests() {
    final x = _u["interests"];
    if (x is List) {
      return x
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .cast<Map<String, dynamic>>()
          .toList();
    }
    return [];
  }

  List<Map<String, dynamic>> _reviews() {
    final x = _u["reviews"];
    if (x is List) {
      return x
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .cast<Map<String, dynamic>>()
          .toList();
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final name = (_u["name"] ?? _u["full_name"] ?? "Unknown").toString().trim();
    final bio = (_u["bio"] ?? "").toString().trim();

    final photoUrl = _absPhotoUrl(
      (_u["profile_photo_url"] ?? _u["photo_url"] ?? "").toString(),
    );

    final xp = int.tryParse("${_u["xp"] ?? 0}") ?? 0;
    final streak = int.tryParse("${_u["streak"] ?? 0}") ?? 0;

    final native = _langs("native");
    final fluent = _langs("fluent");
    final target = _langs("target");
    final interests = _interests();

    final rating = double.tryParse("${_u["rating"] ?? 0}") ?? 0;
    final reviewsCount = int.tryParse("${_u["reviews_count"] ?? 0}") ?? 0;
    final reviews = _reviews();

    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      extendBodyBehindAppBar: true,

      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: FluentzColors.navy,
        actions: [
          IconButton(
            tooltip: "Refresh",
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 6),
        ],
      ),

      // ✅ Only show logout when this is MY profile
      bottomNavigationBar: widget.isMe
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: SizedBox(
                  height: 52,
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text("Logout"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,

      body: Stack(
        children: [
          const BackgroundBlobs(),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else
            ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                80,
                16,
                widget.isMe ? 100 : 24, // ✅ avoid hiding behind logout only for me
              ),
              children: [
                _TopStatsBar(points: xp, streak: streak),
                const SizedBox(height: 14),

                _ProfileHero(
                  name: name.isEmpty ? "Unknown" : name,
                  photoUrl: photoUrl,
                ),
                const SizedBox(height: 16),

                _SectionCard(
                  title: "About",
                  child: Text(
                    bio.isEmpty ? "No bio yet." : bio,
                    style: TextStyle(
                      color: FluentzColors.navy.withOpacity(0.78),
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                if (native.isNotEmpty || fluent.isNotEmpty || target.isNotEmpty)
                  _SectionCard(
                    title: "Languages",
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (native.isNotEmpty) ...[
                          _MiniLabel("Native"),
                          const SizedBox(height: 8),
                          _ChipWrap(
                            items: native.map((e) => (e["name"] ?? "").toString()).toList(),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (fluent.isNotEmpty) ...[
                          _MiniLabel("Fluent"),
                          const SizedBox(height: 8),
                          _ChipWrap(
                            items: fluent.map((e) => (e["name"] ?? "").toString()).toList(),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (target.isNotEmpty) ...[
                          _MiniLabel("Learning"),
                          const SizedBox(height: 8),
                          _ChipWrap(
                            items: target.map((e) => (e["name"] ?? "").toString()).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (native.isNotEmpty || fluent.isNotEmpty || target.isNotEmpty)
                  const SizedBox(height: 12),

                _SectionCard(
                  title: "Interests",
                  child: interests.isEmpty
                      ? Text(
                          "No interests yet.",
                          style: TextStyle(
                            color: FluentzColors.navy.withOpacity(0.65),
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : _ChipWrap(
                          items: interests.map((e) => (e["name"] ?? "").toString()).toList(),
                        ),
                ),
                const SizedBox(height: 12),

                _ReviewsCard(
                  rating: rating,
                  reviewsCount: reviewsCount,
                  reviews: reviews,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/* ----------------- UI Widgets (same as yours) ----------------- */

class _TopStatsBar extends StatelessWidget {
  const _TopStatsBar({required this.points, required this.streak});
  final int points;
  final int streak;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(child: _StatChip(icon: Icons.stars_rounded, label: "Points", value: "$points")),
          const SizedBox(width: 10),
          Expanded(child: _StatChip(icon: Icons.local_fire_department_rounded, label: "Streak", value: "$streak")),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: FluentzColors.lightYellow.withOpacity(0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: FluentzColors.navy),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: FluentzColors.navy.withOpacity(0.75),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.name, required this.photoUrl});
  final String name;
  final String photoUrl;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? "?" : name.trim()[0].toUpperCase();

    return Column(
      children: [
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withOpacity(0.92),
            border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
            boxShadow: [
              BoxShadow(
                color: FluentzColors.navy.withOpacity(0.08),
                blurRadius: 22,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ClipOval(
            child: photoUrl.isEmpty
                ? Center(
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: FluentzColors.navy,
                        fontSize: 32,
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
                          fontSize: 32,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FluentzColors.navy,
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: FluentzColors.navy.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: FluentzColors.navy,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _MiniLabel extends StatelessWidget {
  const _MiniLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: FluentzColors.navy.withOpacity(0.78),
        fontWeight: FontWeight.w900,
        fontSize: 13,
      ),
    );
  }
}

class _ChipWrap extends StatelessWidget {
  const _ChipWrap({required this.items});
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items.where((e) => e.trim().isNotEmpty).map((t) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: FluentzColors.lightYellow.withOpacity(0.45),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
          ),
          child: Text(
            t,
            style: const TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _ReviewsCard extends StatelessWidget {
  const _ReviewsCard({
    required this.rating,
    required this.reviewsCount,
    required this.reviews,
  });

  final double rating;
  final int reviewsCount;
  final List<Map<String, dynamic>> reviews;

  @override
  Widget build(BuildContext context) {
    final r = rating.clamp(0.0, 5.0);

    return _SectionCard(
      title: "Reviews",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Stars(rating: r),
              const SizedBox(width: 10),
              Text(
                "${r.toStringAsFixed(1)}  •  $reviewsCount reviews",
                style: TextStyle(
                  color: FluentzColors.navy.withOpacity(0.72),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (reviews.isEmpty)
            Text(
              "No reviews yet.",
              style: TextStyle(
                color: FluentzColors.navy.withOpacity(0.65),
                fontWeight: FontWeight.w700,
              ),
            )
          else
            Column(
              children: reviews.take(6).map((rev) {
                final reviewer =
                    (rev["reviewer_name"] ?? rev["name"] ?? "Anonymous").toString().trim();
                final rr = double.tryParse("${rev["rating"] ?? 0}") ?? 0;
                final comment = (rev["comment"] ?? rev["text"] ?? "").toString().trim();
                final date = (rev["date"] ?? "").toString().trim();

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.75),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: FluentzColors.navy.withOpacity(0.07)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                reviewer.isEmpty ? "Anonymous" : reviewer,
                                style: const TextStyle(
                                  color: FluentzColors.navy,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            _Stars(rating: rr),
                          ],
                        ),
                        if (date.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            date,
                            style: TextStyle(
                              color: FluentzColors.navy.withOpacity(0.55),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        if (comment.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            comment,
                            style: TextStyle(
                              color: FluentzColors.navy.withOpacity(0.78),
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.rating});
  final double rating;

  @override
  Widget build(BuildContext context) {
    final r = rating.clamp(0.0, 5.0);
    final full = r.floor();
    final half = (r - full) >= 0.5 ? 1 : 0;

    final icons = <Widget>[];
    for (var i = 0; i < full; i++) {
      icons.add(Icon(Icons.star_rounded, size: 16, color: Colors.amber.shade700));
    }
    if (half == 1) {
      icons.add(Icon(Icons.star_half_rounded, size: 16, color: Colors.amber.shade700));
    }
    while (icons.length < 5) {
      icons.add(Icon(Icons.star_outline_rounded, size: 16, color: Colors.amber.shade700));
    }
    return Row(children: icons);
  }
}