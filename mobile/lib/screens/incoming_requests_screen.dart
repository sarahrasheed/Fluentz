import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/fluentz_colors.dart';
import '../services/connection_service.dart';

class RequestsNotificationsScreen extends StatefulWidget {
  const RequestsNotificationsScreen({
    super.key,
    required this.userId,
    required this.userName,
    this.token,
  });

  final String userId;
  final String userName;
  final String? token;

  @override
  State<RequestsNotificationsScreen> createState() =>
      _RequestsNotificationsScreenState();
}

class _RequestsNotificationsScreenState extends State<RequestsNotificationsScreen> {
  late final ConnectionService _service;

  final List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  // 0 = all, 1 = unread
  int _tab = 0;

  @override
  void initState() {
    super.initState();

    _service = ConnectionService(
      userId: widget.userId.trim().toLowerCase(),
      userName: widget.userName.trim(),
      token: widget.token,
    );

    // ✅ Live incoming request -> insert as notification
    _service.onIncomingRequest = (payload) {
      if (!mounted) return;
      final n = _mapReqToNotif(payload);
      if (n == null) return;

      setState(() {
        final id = n['id'].toString();
        _items.removeWhere((e) => e['id'].toString() == id);
        _items.insert(0, n);
      });

      HapticFeedback.selectionClick();
    };

    _load();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final reqs = await _service.fetchIncomingRequests();
      final mapped = reqs
          .map(_mapReqToNotif)
          .whereType<Map<String, dynamic>>()
          .toList();

      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(mapped);
      });
    } catch (e) {
      if (!mounted) return;
      _snack("Failed to load: ${e.toString().replaceAll('Exception: ', '')}");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_tab == 1) {
      return _items.where((e) => (e['is_read'] ?? false) == false).toList();
    }
    return _items;
  }

  void _markAsRead(Map<String, dynamic> n) {
    if ((n['is_read'] ?? false) == true) return;
    setState(() => n['is_read'] = true);
  }

  void _markAllRead() {
    if (_items.isEmpty) return;
    setState(() {
      for (final n in _items) {
        n['is_read'] = true;
      }
    });
  }

  // -------------------------
  // Mapping (backend request -> notification row)
  // -------------------------
  Map<String, dynamic>? _mapReqToNotif(Map<String, dynamic> req) {
    final id = (req["_id"] ?? req["request_id"] ?? "").toString().trim();
    if (id.isEmpty) return null;

    final sender = (req["sender_name"] ?? req["sender_id"] ?? "Unknown").toString();
    final avatarUrl = (req["sender_avatar"] ??
        req["avatar"] ??
        req["photo"] ??
        req["photo_url"] ??
        req["image"] ??
        "")
        .toString();

    final reasons = (req["reasons"] as List?)
        ?.map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        .toList() ??
        const <String>[];

    // If backend returns created_at/time text, use it; otherwise "Just now"
    final time = (req["created_at"] ?? req["time"] ?? "").toString().trim();
    final timeLabel = time.isEmpty ? "Just now" : time;

    return {
      "id": id,
      "type": "request",
      "title": "$sender sent you a connection request",
      "body": reasons.isEmpty ? "Tap to review details" : reasons.join(" • "),
      "time": timeLabel,
      "avatar_url": avatarUrl,
      "is_read": false,
      "_raw": req,
    };
  }

  // -------------------------
  // UI
  // -------------------------
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr, // ✅ English / clean
      child: Scaffold(
        backgroundColor: FluentzColors.bgMain,
        body: Stack(
          children: [
            // ✅ Premium gradient background using your palette
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    FluentzColors.lightYellow.withOpacity(.45),
                    FluentzColors.bgMain,
                    const Color(0xFFEAF2FF),
                    FluentzColors.bgMain,
                  ],
                ),
              ),
            ),

            // ✅ Soft blobs
            Positioned(top: -90, left: -70, child: _blob(FluentzColors.hotYellow.withOpacity(.35), 210)),
            Positioned(bottom: -110, right: -60, child: _blob(FluentzColors.lightBlue.withOpacity(.30), 260)),
            Positioned(top: 140, right: -90, child: _blob(FluentzColors.pink.withOpacity(.22), 190)),

            SafeArea(
              child: Column(
                children: [
                  _topBar(),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                    child: Row(
                      children: [
                        _chip(
                          label: "All",
                          active: _tab == 0,
                          onTap: () => setState(() => _tab = 0),
                        ),
                        const SizedBox(width: 10),
                        _chip(
                          label: "Unread",
                          active: _tab == 1,
                          onTap: () => setState(() => _tab = 1),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: _items.isEmpty ? null : _markAllRead,
                          child: const Text(
                            "Mark all read",
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: _loading
                          ? ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                        itemCount: 7,
                        itemBuilder: (_, __) => _skeletonRow(),
                      )
                          : (_filtered.isEmpty
                          ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 70),
                          Icon(Icons.notifications_none_rounded,
                              size: 72, color: FluentzColors.textSecondary.withOpacity(.55)),
                          const SizedBox(height: 12),
                          const Text(
                            "No notifications",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              color: FluentzColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            "Incoming connection requests will show up here.\nPull down to refresh.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                              color: FluentzColors.textSecondary,
                            ),
                          ),
                        ],
                      )
                          : ListView.builder(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                        itemCount: _filtered.length,
                        itemBuilder: (_, i) {
                          final n = _filtered[i];
                          return _AnimatedIn(
                            index: i,
                            child: _notifTile(
                              n: n,
                              onTap: () => _openDetails(n),
                            ),
                          );
                        },
                      )),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          _roundIcon(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Notifications",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: FluentzColors.navy,
                    letterSpacing: .2,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  "Connection requests & updates",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: FluentzColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          _roundIcon(icon: Icons.refresh_rounded, onTap: _load),
          const SizedBox(width: 10),
          _roundIcon(icon: Icons.more_horiz_rounded, onTap: _moreSheet),
        ],
      ),
    );
  }

  Widget _roundIcon({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Ink(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.70),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(.55)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.06),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Icon(icon, color: FluentzColors.navy, size: 18),
        ),
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final bg = active ? FluentzColors.info.withOpacity(.14) : Colors.white.withOpacity(.70);
    final bd = active ? FluentzColors.info.withOpacity(.35) : Colors.white.withOpacity(.55);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: bd),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.05),
                blurRadius: 14,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: active ? FluentzColors.info : FluentzColors.navy,
            ),
          ),
        ),
      ),
    );
  }

  Widget _notifTile({
    required Map<String, dynamic> n,
    required VoidCallback onTap,
  }) {
    final title = (n['title'] ?? '').toString();
    final body = (n['body'] ?? '').toString();
    final time = (n['time'] ?? '').toString();
    final avatar = (n['avatar_url'] ?? '').toString();
    final isRead = (n['is_read'] ?? false) == true;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          borderRadius: BorderRadius.circular(22),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.76),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white.withOpacity(.60)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(.07),
                      blurRadius: 22,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _avatarSquare(avatar, fallback: _fallbackInitial(title)),
                        Positioned(
                          bottom: -6,
                          right: -6,
                          child: _badgeRequest(),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: isRead ? FontWeight.w800 : FontWeight.w900,
                                    color: FluentzColors.textPrimary,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (!isRead)
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: FluentzColors.info,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: FluentzColors.textSecondary,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.schedule_rounded,
                                  size: 14, color: FluentzColors.textSecondary.withOpacity(.8)),
                              const SizedBox(width: 6),
                              Text(
                                time,
                                style: TextStyle(
                                  color: FluentzColors.textSecondary.withOpacity(.9),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                              const Spacer(),
                              Icon(Icons.chevron_right_rounded,
                                  color: FluentzColors.textSecondary.withOpacity(.6)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _avatarSquare(String url, {required String fallback}) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            FluentzColors.navy.withOpacity(.12),
            Colors.white.withOpacity(.90),
          ],
        ),
        border: Border.all(color: Colors.white.withOpacity(.70)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.06),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: url.trim().isEmpty
            ? Center(
          child: Text(
            fallback,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: FluentzColors.navy,
              fontSize: 18,
            ),
          ),
        )
            : Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Center(
            child: Text(
              fallback,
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

  String _fallbackInitial(String title) {
    final t = title.trim();
    if (t.isEmpty) return "?";
    return t.characters.first.toUpperCase();
  }

  Widget _badgeRequest() {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: FluentzColors.purple,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.10),
            blurRadius: 10,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: const Icon(Icons.person_add_alt_1_rounded, size: 14, color: Colors.white),
    );
  }

  Widget _skeletonRow() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      height: 92,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.70),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withOpacity(.60)),
      ),
    );
  }

  Widget _blob(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(.25),
            blurRadius: 90,
            spreadRadius: 10,
          )
        ],
      ),
    );
  }

  // -------------------------
  // Details bottom sheet (accept / decline)
  // -------------------------
  void _openDetails(Map<String, dynamic> n) {
    _markAsRead(n);

    final id = n['id'].toString();
    final title = (n['title'] ?? '').toString();
    final body = (n['body'] ?? '').toString();
    final avatar = (n['avatar_url'] ?? '').toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(.35),
      builder: (_) {
        return DraggableScrollableSheet(
          initialChildSize: .46,
          minChildSize: .34,
          maxChildSize: .86,
          builder: (context, ctrl) {
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(.92),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                    border: Border.all(color: Colors.white.withOpacity(.70)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(.10),
                        blurRadius: 26,
                        offset: const Offset(0, -10),
                      ),
                    ],
                  ),
                  child: ListView(
                    controller: ctrl,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                    children: [
                      Center(
                        child: Container(
                          width: 46,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          _avatarSquare(avatar, fallback: _fallbackInitial(title)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: FluentzColors.textPrimary,
                                height: 1.2,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),

                      if (body.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          body,
                          style: const TextStyle(
                            color: FluentzColors.textSecondary,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),

                      Row(
                        children: [
                          Expanded(
                            child: _actionBtn(
                              label: "Decline",
                              icon: Icons.close_rounded,
                              bg: FluentzColors.error.withOpacity(.12),
                              fg: FluentzColors.error,
                              onTap: () async {
                                await _respondAndRemove(id, accept: false);
                                if (context.mounted) Navigator.pop(context);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _actionBtn(
                              label: "Accept",
                              icon: Icons.check_rounded,
                              bg: FluentzColors.success.withOpacity(.12),
                              fg: FluentzColors.success,
                              onTap: () async {
                                await _respondAndRemove(id, accept: true);
                                if (context.mounted) Navigator.pop(context);
                              },
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      Text(
                        "Swipe down to dismiss",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: FluentzColors.textSecondary.withOpacity(.9),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _respondAndRemove(String requestId, {required bool accept}) async {
    try {
      await _service.respondToRequest(requestId, accept);
      if (!mounted) return;
      setState(() => _items.removeWhere((e) => e['id'].toString() == requestId));
      HapticFeedback.mediumImpact();
    } catch (_) {
      _snack("Something went wrong");
    }
  }

  Widget _actionBtn({
    required String label,
    required IconData icon,
    required Color bg,
    required Color fg,
    required Future<void> Function() onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          HapticFeedback.lightImpact();
          await onTap();
        },
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: FluentzColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: FluentzColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _moreSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(.35),
      builder: (_) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.92),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                border: Border.all(color: Colors.white.withOpacity(.70)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      leading: const Icon(Icons.done_all_rounded, color: FluentzColors.navy),
                      title: const Text(
                        "Mark all read",
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _markAllRead();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.refresh_rounded, color: FluentzColors.navy),
                      title: const Text(
                        "Refresh",
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      onTap: () async {
                        Navigator.pop(context);
                        await _load();
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }
}

/// ✅ Animated entry: fade + slight slide up (staggered by index)
class _AnimatedIn extends StatefulWidget {
  const _AnimatedIn({required this.child, required this.index});

  final Widget child;
  final int index;

  @override
  State<_AnimatedIn> createState() => _AnimatedInState();
}

class _AnimatedInState extends State<_AnimatedIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();

    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );

    _opacity = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    _slide = Tween<Offset>(begin: const Offset(0, .08), end: Offset.zero)
        .animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));

    Future.delayed(Duration(milliseconds: 60 * widget.index), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}