import 'package:flutter/material.dart';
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

  @override
  void initState() {
    super.initState();

    // تهيئة الـ service
    _connectionService = ConnectionService(
      userId: widget.userId,
      userName: widget.userName,
    );

    // جلب الطلبات الواردة من الخدمة
    _loadIncomingRequests();

    // الاستماع للطلبات الواردة عبر WebSocket
    _connectionService.onIncomingRequest = (payload) {
      setState(() {
        incomingRequests.insert(0, payload);
      });
    };
  }

  @override
  void dispose() {
    _connectionService.dispose();
    super.dispose();
  }

  // ================= جلب الطلبات =================
  Future<void> _loadIncomingRequests() async {
    try {
      final requests = await _connectionService.fetchIncomingRequests();
      setState(() {
        incomingRequests = requests;
      });
    } catch (e) {
      debugPrint("Failed to load incoming requests: $e");
    }
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow.withOpacity(.25),
      appBar: AppBar(
        title: const Text(
          "Incoming Requests",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: FluentzColors.lightYellow,
        foregroundColor: FluentzColors.navy,
        elevation: 0,
      ),
      body: incomingRequests.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: incomingRequests.length,
        itemBuilder: (_, i) {
          final req = incomingRequests[i];
          final sender = req["sender_name"] ?? req["sender_id"];

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: FluentzColors.navy.withOpacity(.15),
                    child: Text(
                      sender[0].toUpperCase(),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: FluentzColors.navy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sender,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: FluentzColors.navy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          "Wants to connect with you",
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      _actionButton(
                        icon: Icons.close,
                        color: Colors.red,
                        onTap: () async {
                          try {
                            await _connectionService.respondToRequest(req["_id"], false);
                            setState(() {
                              incomingRequests.removeAt(i);
                            });
                          } catch (_) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("Something went wrong")),
                            );
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      _actionButton(
                        icon: Icons.check,
                        color: Colors.green,
                        onTap: () async {
                          try {
                            await _connectionService.respondToRequest(req["_id"], true);
                            setState(() {
                              incomingRequests.removeAt(i);
                            });
                          } catch (_) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("Something went wrong")),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _actionButton({required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: color),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.inbox_outlined, size: 80, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            "No incoming requests",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}
