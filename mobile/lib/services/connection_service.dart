import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';

class ConnectionService {
  static const int _backendPort = 8000;

  // ✅ Use correct host for web vs android emulator
  String get _host => kIsWeb ? "127.0.0.1" : "10.0.2.2";

  String get _httpBase => "http://$_host:$_backendPort";
  String get _wsBase => "ws://$_host:$_backendPort";

  final String userId;
  final String userName;

  /// ✅ Optional JWT token (fixes WS 403 in most setups)
  final String? token;

  WebSocketChannel? _channel;

  void Function(Map<String, dynamic>)? onIncomingRequest;
  void Function(Map<String, dynamic>)? onConnectionAccepted;

  ConnectionService({
    required this.userId,
    required this.userName,
    this.token,
  }) {
    _connectSocket();
  }

  // ================= WebSocket =================

  void _connectSocket() {
    final qp = <String, String>{
      "user_id": userId.trim().toLowerCase(),
    };

    // ✅ If backend requires token, send it (common cause of 403)
    if (token != null && token!.trim().isNotEmpty) {
      qp["token"] = token!.trim();
    }

    final uri = Uri(
      scheme: "ws",
      host: _host,
      port: _backendPort,
      path: "/ws",
      queryParameters: qp,
    );

    try {
      _channel = IOWebSocketChannel.connect(uri);

      _channel!.stream.listen(
            (event) {
          // ignore non-string frames safely
          final raw = event?.toString() ?? "";
          if (raw.isEmpty) return;

          Map<String, dynamic> data;
          try {
            data = jsonDecode(raw) as Map<String, dynamic>;
          } catch (e) {
            // not JSON frame
            return;
          }

          final action = (data["action"] ?? data["type"] ?? "").toString();

          final payload = (data["payload"] is Map)
              ? Map<String, dynamic>.from(data["payload"] as Map)
              : <String, dynamic>{};

          if (action == "incoming_request") {
            onIncomingRequest?.call(payload.isNotEmpty ? payload : data);
          } else if (action == "connection_accepted") {
            onConnectionAccepted?.call(payload.isNotEmpty ? payload : data);
          }
        },
        onError: (e) {
          // You will see the 403 here depending on backend lib
          // but FastAPI usually rejects before upgrade, so it appears in backend logs.
          // print("WS ERROR => $e");
        },
        onDone: () {
          // print("WS CLOSED");
        },
      );
    } catch (_) {
      // print("Failed to connect websocket");
    }
  }

  // ================= HTTP =================
  // ❗ Update these paths to match your FastAPI routes (from /docs)
  static const String _sendRequestPath = "/connection_request";
  static const String _respondPath = "/connection_response";
  static const String _incomingPathPrefix = "/connection_requests"; // + "/{userId}"

  Map<String, String> _headers() {
    final h = <String, String>{"Content-Type": "application/json"};
    if (token != null && token!.trim().isNotEmpty) {
      h["Authorization"] = "Bearer ${token!.trim()}";
    }
    return h;
  }

  Future<void> sendConnectionRequest({
    required String receiverId,
    required String receiverName,
    required String targetLanguage,
    List<String> reasons = const [],
  }) async {
    final url = Uri.parse("$_httpBase$_sendRequestPath");

    final res = await http.post(
      url,
      headers: _headers(),
      body: jsonEncode({
        "sender_id": userId.trim().toLowerCase(),
        "sender_name": userName.trim(),
        "receiver_id": receiverId.trim().toLowerCase(),
        "receiver_name": receiverName.trim(),
        "target_language": targetLanguage.trim().toLowerCase(),
        "reasons": reasons,
      }),
    );

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception(
        "Failed to send request: ${res.statusCode} ${res.body}",
      );
    }
  }

  Future<void> respondToRequest(String requestId, bool accept) async {
    final url = Uri.parse("$_httpBase$_respondPath");

    final res = await http.post(
      url,
      headers: _headers(),
      body: jsonEncode({
        "request_id": requestId,
        "action": accept ? "accept" : "reject",
      }),
    );

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception(
        "Failed to respond: ${res.statusCode} ${res.body}",
      );
    }
  }

  Future<List<Map<String, dynamic>>> fetchIncomingRequests() async {
    final uid = userId.trim().toLowerCase();
    final url = Uri.parse("$_httpBase$_incomingPathPrefix/$uid");

    final res = await http.get(url, headers: _headers());

    if (res.statusCode == 200) {
      final decoded = jsonDecode(res.body);
      final List list = decoded is List ? decoded : (decoded["items"] as List? ?? []);
      return list
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .cast<Map<String, dynamic>>()
          .toList();
    }

    throw Exception("Failed to fetch incoming requests: ${res.statusCode} ${res.body}");
  }

  void dispose() {
    _channel?.sink.close();
    _channel = null;
  }
}
