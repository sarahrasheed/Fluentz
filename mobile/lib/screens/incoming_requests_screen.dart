import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shimmer/shimmer.dart';

import '../theme/fluentz_colors.dart';
import '../services/connection_service.dart';

class IncomingRequestsScreen extends StatefulWidget {
  const IncomingRequestsScreen({
    super.key,
    required this.userId,
    required this.userName,
  });

  final String userId;
  final String userName;

  @override
  State<IncomingRequestsScreen> createState() => _IncomingRequestsScreenState();
}

class _IncomingRequestsScreenState extends State<IncomingRequestsScreen> {
  late ConnectionService _connectionService;

  List<Map<String, dynamic>> incomingRequests = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();

    _connectionService = ConnectionService(
      userId: widget.userId.trim().toLowerCase(),
      userName: widget.userName.trim(),
    );

    _loadIncomingRequests();

    _connectionService.onIncomingRequest = (payload) {
      setState(() => incomingRequests.insert(0, payload));
    };
  }

  @override
  void dispose() {
    _connectionService.dispose();
    super.dispose();
  }

  Future<void> _loadIncomingRequests() async {
    setState(() => _loading = true);
    try {
      final requests = await _connectionService.fetchIncomingRequests();
      setState(() => incomingRequests = requests);
    } catch (e) {
      debugPrint("Failed to load incoming requests: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // ✅ Background gradient
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  FluentzColors.lightYellow.withOpacity(.55),
                  const Color(0xFFF6F7FF),
                  const Color(0xFFEAF2FF),
                  FluentzColors.lightYellow.withOpacity(.35),
                ],
              ),
            ),
          ),

          // ✅ Decorative blobs
          Positioned(top: -90, left: -70, child: _blob(const Color(0xFFFFE6A8), 210)),
          Positioned(bottom: -110, right: -60, child: _blob(const Color(0xFFCFE7FF), 260)),
          Positioned(top: 140, right: -90, child: _blob(const Color(0xFFFFD1E8), 190)),

          SafeArea(
            child: Column(
              children: [
                _fancyAppBar(),

                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadIncomingRequests,
                    child: _loading
                        ? _shimmerList()
                        : (incomingRequests.isEmpty
                        ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [_buildEmptyState()],
                    )
                        : ListView.builder(
                      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                      itemCount: incomingRequests.length,
                      itemBuilder: (_, i) {
                        final req = incomingRequests[i];

                        final sender = (req["sender_name"] ?? req["sender_id"] ?? "Unknown").toString();
                        final requestId = (req["_id"] ?? req["request_id"] ?? "").toString();

                        // ✅ try to find avatar in common keys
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

                        return _AnimatedIn(
                          index: i,
                          child: _requestCard(
                            sender: sender,
                            avatarUrl: avatarUrl,
                            reasons: reasons,
                            onReject: () async {
                              try {
                                await _connectionService.respondToRequest(requestId, false);
                                setState(() => incomingRequests.removeAt(i));
                              } catch (_) {
                                _snack(context, "Something went wrong");
                              }
                            },
                            onAccept: () async {
                              try {
                                await _connectionService.respondToRequest(requestId, true);
                                setState(() => incomingRequests.removeAt(i));
                              } catch (_) {
                                _snack(context, "Something went wrong");
                              }
                            },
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
    );
  }

  // -------------------- App Bar --------------------

  Widget _fancyAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.of(context).maybePop(),
              child: Ink(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.65),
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
                child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: FluentzColors.navy),
              ),
            ),
          ),
          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Incoming Requests",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: FluentzColors.navy,
                    letterSpacing: .2,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  "People who want to connect",
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF6B7280),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(.70),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withOpacity(.55)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.06),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.notifications_none_rounded, size: 18, color: FluentzColors.navy),
                const SizedBox(width: 6),
                Text(
                  "${incomingRequests.length}",
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: FluentzColors.navy,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------- Card --------------------

  Widget _requestCard({
    required String sender,
    required String avatarUrl,
    required List<String> reasons,
    required Future<void> Function() onReject,
    required Future<void> Function() onAccept,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(.62),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: Colors.white.withOpacity(.50)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.08),
                  blurRadius: 24,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _avatar(sender: sender, avatarUrl: avatarUrl),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sender,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                            color: FluentzColors.navy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: const [
                            Icon(Icons.link_rounded, size: 16, color: Color(0xFF6B7280)),
                            SizedBox(width: 6),
                            Text(
                              "Wants to connect with you",
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF6B7280),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        if (reasons.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const Text(
                            "Reasons",
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: FluentzColors.navy,
                              letterSpacing: .2,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: reasons.map(_reasonChip).toList(),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _pillButton(
                                label: "Decline",
                                icon: Icons.close_rounded,
                                tone: _Tone.danger,
                                onTap: onReject,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _pillButton(
                                label: "Accept",
                                icon: Icons.check_rounded,
                                tone: _Tone.success,
                                onTap: onAccept,
                              ),
                            ),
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
    );
  }

  Widget _avatar({required String sender, required String avatarUrl}) {
    final initial = sender.trim().isNotEmpty ? sender.trim()[0].toUpperCase() : "?";

    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            FluentzColors.navy.withOpacity(.18),
            const Color(0xFFFFFFFF).withOpacity(.55),
          ],
        ),
        border: Border.all(color: Colors.white.withOpacity(.65)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.06),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: (avatarUrl.trim().isNotEmpty)
            ? Image.network(
          avatarUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _initial(initial),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Shimmer.fromColors(
              baseColor: Colors.grey.shade300,
              highlightColor: Colors.grey.shade100,
              child: Container(color: Colors.white),
            );
          },
        )
            : _initial(initial),
      ),
    );
  }

  Widget _initial(String initial) {
    return Center(
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w900,
          color: FluentzColors.navy,
        ),
      ),
    );
  }

  Widget _reasonChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            FluentzColors.lightYellow.withOpacity(.55),
            Colors.white.withOpacity(.70),
          ],
        ),
        border: Border.all(color: Colors.white.withOpacity(.70)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.05),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: FluentzColors.navy,
        ),
      ),
    );
  }

  Widget _pillButton({
    required String label,
    required IconData icon,
    required _Tone tone,
    required Future<void> Function() onTap,
  }) {
    final bg = tone == _Tone.success ? const Color(0xFFECFDF3) : const Color(0xFFFFF1F2);
    final fg = tone == _Tone.success ? const Color(0xFF16A34A) : const Color(0xFFDC2626);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () async {
          HapticFeedback.lightImpact();
          await onTap();
        },
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg.withOpacity(.85),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withOpacity(.65)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.06),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: fg,
                  letterSpacing: .2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------- Loading / Empty --------------------

  Widget _shimmerList() {
    return ListView.builder(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      itemCount: 6,
      itemBuilder: (_, __) {
        return Shimmer.fromColors(
          baseColor: Colors.grey.shade300,
          highlightColor: Colors.grey.shade100,
          child: Container(
            margin: const EdgeInsets.only(bottom: 14),
            height: 130,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.55),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withOpacity(.55)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(.08),
                    blurRadius: 26,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.inbox_outlined, size: 74, color: Color(0xFF9CA3AF)),
                  SizedBox(height: 14),
                  Text(
                    "No incoming requests",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: FluentzColors.navy,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    "When someone requests to connect, it will appear here.\nPull down to refresh.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: Color(0xFF6B7280),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // -------------------- Helpers --------------------

  Widget _blob(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withOpacity(.55),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(.25),
            blurRadius: 80,
            spreadRadius: 10,
          ),
        ],
      ),
    );
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }
}

enum _Tone { success, danger }

/// ✅ Animated entry: fade + slight slide up (staggered by index)
class _AnimatedIn extends StatefulWidget {
  const _AnimatedIn({required this.child, required this.index});

  final Widget child;
  final int index;

  @override
  State<_AnimatedIn> createState() => _AnimatedInState();
}

class _AnimatedInState extends State<_AnimatedIn> with SingleTickerProviderStateMixin {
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
