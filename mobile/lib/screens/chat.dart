import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';
import '../widgets/auth_feedback.dart';

import 'Chatscreen.dart';
import 'Connection.dart';

class ChatScreen extends StatefulWidget {
  final String currentUserId;
  final VoidCallback? onGoHome;

  const ChatScreen({
    super.key,
    required this.currentUserId,
    this.onGoHome,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const int _backendPort = 8000;

  bool _loading = true;
  String _query = "";

  final List<_ChatThread> _threads = [];
  final List<Connection> _partners = [];
  final List<_IncomingRequest> _incoming = [];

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
    _initData();
  }

  Future<void> _initData() async {
    setState(() => _loading = true);

    try {
      await _loadConnectedPartners();
      await _loadIncomingRequests();
    } catch (_) {
      if (mounted) {
        showAuthError(context, "Failed to load chats data.");
      }
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadConnectedPartners() async {
    final res = await http.get(
      Uri.parse("${_baseUrl()}/user_connections/${widget.currentUserId}"),
    );

    if (res.statusCode != 200) {
      if (mounted) {
        showAuthError(context, "Failed to load connections: ${res.body}");
      }
      return;
    }

    final data = jsonDecode(res.body) as List;
    final conns = data
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .map((e) => Connection.fromJson(e))
        .toList();

    _partners
      ..clear()
      ..addAll(conns);

    _threads
      ..clear()
      ..addAll(conns.map((c) {
        return _ChatThread(
          partnerId: c.userId,
          partnerName: c.userName,
          partnerPhotoUrl: "",
          lastMessage: "Tap to start chatting…",
          timeLabel: "",
          unread: 0,
        );
      }));
  }

  Future<void> _loadIncomingRequests() async {
    final res = await http.get(
      Uri.parse("${_baseUrl()}/connection_requests/${widget.currentUserId}"),
    );

    if (res.statusCode != 200) {
      if (mounted) {
        showAuthError(context, "Failed to load incoming requests: ${res.body}");
      }
      return;
    }

    final data = jsonDecode(res.body) as List;

    _incoming
      ..clear()
      ..addAll(
        data.whereType<Map>().map((e) {
          final map = e.map((k, v) => MapEntry(k.toString(), v));

          final senderId = (map["sender_id"] ?? "").toString();
          final senderNameRaw = (map["sender_name"] ?? "").toString().trim();

          return _IncomingRequest(
            requestId: (map["_id"] ?? "").toString(),
            userId: senderId,
            name: senderNameRaw.isNotEmpty ? senderNameRaw : "User $senderId",
            photoUrl: (map["sender_photo_url"] ?? "").toString(),
          );
        }),
      );
  }

  Future<void> _respondToRequest({
    required String requestId,
    required bool accept,
  }) async {
    final res = await http.post(
      Uri.parse("${_baseUrl()}/connection_response"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "request_id": requestId,
        "action": accept ? "accept" : "reject",
      }),
    );

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception("Failed to respond: ${res.body}");
    }
  }

  List<_ChatThread> get _filteredThreads {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return List<_ChatThread>.from(_threads);
    return _threads
        .where((t) => t.partnerName.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _openIncomingRequests() async {
    await _loadIncomingRequests();
    if (mounted) setState(() {});

    final result = await showModalBottomSheet<_IncomingResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.35),
      builder: (_) {
        return _IncomingRequestsSheet(
          baseUrl: _baseUrl(),
          absPhotoUrl: _absPhotoUrl,
          items: List<_IncomingRequest>.from(_incoming),
          onAccept: (req) async {
            await _respondToRequest(requestId: req.requestId, accept: true);
          },
          onReject: (req) async {
            await _respondToRequest(requestId: req.requestId, accept: false);
          },
        );
      },
    );

    if (result == null) return;

    if (result.action == "go_home") {
      widget.onGoHome?.call();
      return;
    }

    await _loadConnectedPartners();
    await _loadIncomingRequests();
    if (mounted) setState(() {});
  }

  Future<void> _openPartnersPicker() async {
    final picked = await showModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.35),
      builder: (_) {
        return _PartnersPickerSheet(
          baseUrl: _baseUrl(),
          absPhotoUrl: _absPhotoUrl,
          partners: List<Connection>.from(_partners),
        );
      },
    );

    if (picked == null) return;

    if (picked == "open_incoming") {
      _openIncomingRequests();
      return;
    }

    if (picked is _PickedPartner) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatDetailScreen(
            currentUserId: widget.currentUserId,
            receiverId: picked.userId,
            receiverName: picked.name,
            messages: const [],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final threads = _filteredThreads;

    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: FluentzColors.navy,
        title: const Text(
          "Chats",
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: "Refresh",
            onPressed: () async {
              await _initData();
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
          _TopBadgeIconButton(
            tooltip: "Incoming requests",
            icon: Icons.person_add_alt_1_rounded,
            count: _incoming.length,
            onTap: _openIncomingRequests,
          ),
          _TopBadgeIconButton(
            tooltip: "Connected partners",
            icon: Icons.groups_rounded,
            count: _partners.length,
            onTap: _openPartnersPicker,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Stack(
        children: [
          const BackgroundBlobs(),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: _SearchBar(
                    hint: "Search chats…",
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : threads.isEmpty
                          ? _EmptyChatsState(
                              onStartChat: _openPartnersPicker,
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                              itemCount: threads.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final t = threads[i];
                                return _ChatRow(
                                  name: t.partnerName,
                                  photoUrl: _absPhotoUrl(t.partnerPhotoUrl),
                                  lastMessage: t.lastMessage,
                                  time: t.timeLabel,
                                  unread: t.unread,
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ChatDetailScreen(
                                          currentUserId: widget.currentUserId,
                                          receiverId: t.partnerId,
                                          receiverName: t.partnerName,
                                          messages: const [],
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =========================
// Models
// =========================
class _ChatThread {
  final String partnerId;
  final String partnerName;
  final String partnerPhotoUrl;
  final String lastMessage;
  final String timeLabel;
  final int unread;

  _ChatThread({
    required this.partnerId,
    required this.partnerName,
    required this.partnerPhotoUrl,
    required this.lastMessage,
    required this.timeLabel,
    required this.unread,
  });
}

class _IncomingRequest {
  final String requestId;
  final String userId;
  final String name;
  final String photoUrl;

  _IncomingRequest({
    required this.requestId,
    required this.userId,
    required this.name,
    required this.photoUrl,
  });
}

class _PickedPartner {
  final String userId;
  final String name;
  _PickedPartner({required this.userId, required this.name});
}

class _IncomingResult {
  final List<String> removedIds;
  final List<_IncomingRequest> accepted;
  final String? action;

  _IncomingResult({
    required this.removedIds,
    required this.accepted,
    this.action,
  });
}

class _TopBadgeIconButton extends StatelessWidget {
  const _TopBadgeIconButton({
    required this.tooltip,
    required this.icon,
    required this.count,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: SizedBox(
            width: 46,
            height: 46,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: Icon(icon, color: FluentzColors.navy),
                ),
                if (count > 0)
                  Positioned(
                    top: 6,
                    right: 2,
                    child: Container(
                      constraints:
                          const BoxConstraints(minWidth: 18, minHeight: 18),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red.shade600,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Center(
                        child: Text(
                          count > 99 ? "99+" : "$count",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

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
          Icon(Icons.search_rounded,
              color: FluentzColors.navy.withOpacity(0.55)),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              cursorColor: FluentzColors.lightBlue,
              style: const TextStyle(
                color: FluentzColors.navy,
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(
                  color: FluentzColors.navy.withOpacity(0.45),
                  fontWeight: FontWeight.w700,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({
    required this.name,
    required this.photoUrl,
    required this.lastMessage,
    required this.time,
    required this.unread,
    required this.onTap,
  });

  final String name;
  final String photoUrl;
  final String lastMessage;
  final String time;
  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? "?" : name.trim()[0].toUpperCase();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.92),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 16,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              _Avatar(photoUrl: photoUrl, initial: initial, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? "Unknown" : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: FluentzColors.navy,
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: FluentzColors.navy.withOpacity(0.62),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    time,
                    style: TextStyle(
                      color: FluentzColors.navy.withOpacity(0.45),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (unread > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: FluentzColors.hotYellow.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: FluentzColors.navy.withOpacity(0.10),
                        ),
                      ),
                      child: Text(
                        unread > 99 ? "99+" : "$unread",
                        style: const TextStyle(
                          color: FluentzColors.navy,
                          fontWeight: FontWeight.w900,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.photoUrl,
    required this.initial,
    this.size = 46,
  });

  final String photoUrl;
  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    final border = Border.all(color: FluentzColors.navy.withOpacity(0.10));

    if (photoUrl.trim().isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: FluentzColors.lightYellow.withOpacity(0.75),
          border: border,
        ),
        child: Center(
          child: Text(
            initial,
            style: const TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, border: border),
      child: ClipOval(
        child: Image.network(
          photoUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return Container(
              color: FluentzColors.lightYellow.withOpacity(0.75),
              child: Center(
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: FluentzColors.navy,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: Border.all(color: fg.withOpacity(0.18)),
          ),
          child: Icon(icon, color: fg),
        ),
      ),
    );
  }
}

class _SheetEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonText;
  final VoidCallback onPressed;

  const _SheetEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 30, 12, 10),
      child: Column(
        children: [
          Icon(
            icon,
            size: 52,
            color: FluentzColors.navy.withOpacity(0.55),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 18,
              color: FluentzColors.navy,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: FluentzColors.navy.withOpacity(0.7),
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: FluentzColors.navy,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 12,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              buttonText,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyChatsState extends StatelessWidget {
  const _EmptyChatsState({required this.onStartChat});
  final VoidCallback onStartChat;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 56,
              color: FluentzColors.navy.withOpacity(0.55),
            ),
            const SizedBox(height: 12),
            const Text(
              "No chats yet",
              style: TextStyle(
                color: FluentzColors.navy,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Start your first chat from your connected partners.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: FluentzColors.navy.withOpacity(0.70),
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onStartChat,
                icon: const Icon(Icons.groups_rounded),
                label: const Text(
                  "Choose a partner",
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: FluentzColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartnersPickerSheet extends StatefulWidget {
  const _PartnersPickerSheet({
    required this.baseUrl,
    required this.absPhotoUrl,
    required this.partners,
  });

  final String baseUrl;
  final String Function(String raw) absPhotoUrl;
  final List<Connection> partners;

  @override
  State<_PartnersPickerSheet> createState() => _PartnersPickerSheetState();
}

class _PartnersPickerSheetState extends State<_PartnersPickerSheet> {
  String _q = "";

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final list = q.isEmpty
        ? widget.partners
        : widget.partners
            .where((p) => p.userName.toLowerCase().contains(q))
            .toList();

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.97),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border.all(color: Colors.white.withOpacity(.70)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.12),
              blurRadius: 24,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (context, ctrl) {
            return ListView(
              controller: ctrl,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.groups_rounded, color: FluentzColors.navy),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        "Connected partners",
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          color: FluentzColors.navy,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _SearchBar(
                  hint: "Search partners…",
                  onChanged: (v) => setState(() => _q = v),
                ),
                const SizedBox(height: 12),
                if (list.isEmpty)
                  _SheetEmptyState(
                    icon: Icons.groups_rounded,
                    title: "No connected partners yet",
                    subtitle: "Accept users from incoming requests first.",
                    buttonText: "Open incoming requests",
                    onPressed: () {
                      Navigator.pop(context, "open_incoming");
                    },
                  )
                else
                  ...list.map((p) {
                    final initial = p.userName.trim().isEmpty
                        ? "?"
                        : p.userName.trim()[0].toUpperCase();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: FluentzColors.navy.withOpacity(0.08)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 16,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          _Avatar(photoUrl: "", initial: initial, size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              p.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: FluentzColors.navy,
                                fontWeight: FontWeight.w900,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.pop(
                                context,
                                _PickedPartner(
                                  userId: p.userId,
                                  name: p.userName,
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: FluentzColors.navy,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              "Start chat",
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _IncomingRequestsSheet extends StatefulWidget {
  const _IncomingRequestsSheet({
    required this.baseUrl,
    required this.absPhotoUrl,
    required this.items,
    required this.onAccept,
    required this.onReject,
  });

  final String baseUrl;
  final String Function(String raw) absPhotoUrl;
  final List<_IncomingRequest> items;
  final Future<void> Function(_IncomingRequest request) onAccept;
  final Future<void> Function(_IncomingRequest request) onReject;

  @override
  State<_IncomingRequestsSheet> createState() => _IncomingRequestsSheetState();
}

class _IncomingRequestsSheetState extends State<_IncomingRequestsSheet> {
  String _q = "";
  final List<_IncomingRequest> _items = [];
  final List<_IncomingRequest> _accepted = [];
  final List<String> _removedIds = [];

  @override
  void initState() {
    super.initState();
    _items.addAll(widget.items);
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final list = q.isEmpty
        ? _items
        : _items.where((x) => x.name.toLowerCase().contains(q)).toList();

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.97),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border.all(color: Colors.white.withOpacity(.70)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.12),
              blurRadius: 24,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (context, ctrl) {
            return ListView(
              controller: ctrl,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.person_add_alt_1_rounded,
                        color: FluentzColors.navy),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        "Incoming requests",
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          color: FluentzColors.navy,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Navigator.pop(
                          context,
                          _IncomingResult(
                            removedIds: _removedIds,
                            accepted: _accepted,
                          ),
                        );
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _SearchBar(
                  hint: "Search requests…",
                  onChanged: (v) => setState(() => _q = v),
                ),
                const SizedBox(height: 12),
                if (list.isEmpty)
                  _SheetEmptyState(
                    icon: Icons.inbox_rounded,
                    title: "No incoming requests",
                    subtitle:
                        "Go to the Home screen and send connection requests.",
                    buttonText: "Go to Home",
                    onPressed: () {
                      Navigator.pop(
                        context,
                        _IncomingResult(
                          removedIds: _removedIds,
                          accepted: _accepted,
                          action: "go_home",
                        ),
                      );
                    },
                  )
                else
                  ...list.map((r) {
                    final initial = r.name.trim().isEmpty
                        ? "?"
                        : r.name.trim()[0].toUpperCase();
                    final photoUrl = widget.absPhotoUrl(r.photoUrl);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: FluentzColors.navy.withOpacity(0.08)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 16,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          _Avatar(
                            photoUrl: photoUrl,
                            initial: initial,
                            size: 48,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              r.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: FluentzColors.navy,
                                fontWeight: FontWeight.w900,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _CircleIconBtn(
                            icon: Icons.close_rounded,
                            bg: Colors.red.withOpacity(0.12),
                            fg: Colors.red.shade700,
                            onTap: () async {
                              try {
                                await widget.onReject(r);
                                setState(() {
                                  _items
                                      .removeWhere((x) => x.userId == r.userId);
                                  _removedIds.add(r.userId);
                                });
                              } catch (_) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("Failed to reject request"),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                          const SizedBox(width: 10),
                          _CircleIconBtn(
                            icon: Icons.check_rounded,
                            bg: Colors.green.withOpacity(0.12),
                            fg: Colors.green.shade700,
                            onTap: () async {
                              try {
                                await widget.onAccept(r);
                                setState(() {
                                  _items
                                      .removeWhere((x) => x.userId == r.userId);
                                  _removedIds.add(r.userId);
                                  _accepted.add(r);
                                });
                              } catch (_) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("Failed to accept request"),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ],
                      ),
                    );
                  }).toList(),
              ],
            );
          },
        ),
      ),
    );
  }
}
