import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/io.dart';

class ConnectionService {
  static const int _backendPort = 8000;
  final String _httpBase = "http://10.0.2.2:$_backendPort";

  final String userId;
  final String userName;

  late IOWebSocketChannel _channel;

  void Function(Map<String, dynamic>)? onIncomingRequest;
  void Function(Map<String, dynamic>)? onConnectionAccepted;

  ConnectionService({
    required this.userId,
    required this.userName,
  }) {
    _connectSocket();
  }

  void _connectSocket() {
    final uri = Uri(
      scheme: 'ws',
      host: '10.0.2.2',
      port: _backendPort,
      path: '/ws',
      queryParameters: {'user_id': userId},
    );

    _channel = IOWebSocketChannel.connect(uri);

    _channel.stream.listen((event) {
      print("WS RAW => $event");

      Map<String, dynamic> data;
      try {
        data = jsonDecode(event) as Map<String, dynamic>;
      } catch (e) {
        print("WS JSON decode error: $e");
        return;
      }

      final action = (data["action"] ?? "").toString();
      final payload = (data["payload"] is Map)
          ? Map<String, dynamic>.from(data["payload"] as Map)
          : <String, dynamic>{};

      if (action == "incoming_request") {
        onIncomingRequest?.call(payload);
      } else if (action == "connection_accepted") {
        onConnectionAccepted?.call(payload.isNotEmpty ? payload : data);
      } else if (data["type"] == "connection_accepted") {
        onConnectionAccepted?.call(data);
      }
    }, onError: (e) {
      print("WS ERROR => $e");
    }, onDone: () {
      print("WS CLOSED");
    });
  }

  // ================= HTTP =================

  Future<void> sendConnectionRequest({
    required String receiverId,
    required String receiverName,
    required String targetLanguage,
    List<String> reasons = const [],
  }) async {
    final res = await http.post(
      Uri.parse("$_httpBase/connection_request"),
      headers: {"Content-Type": "application/json"},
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
      throw Exception("Failed to send request: ${res.statusCode} ${res.body}");
    }
  }

  Future<void> respondToRequest(String requestId, bool accept) async {
    final res = await http.post(
      Uri.parse("$_httpBase/connection_response"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "request_id": requestId,
        "action": accept ? "accept" : "reject",
      }),
    );

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception("Failed to respond: ${res.statusCode} ${res.body}");
    }
  }

  Future<List<Map<String, dynamic>>> fetchIncomingRequests() async {
    final url = Uri.parse("$_httpBase/connection_requests/${userId.trim().toLowerCase()}");
    final res = await http.get(url);

    if (res.statusCode == 200) {
      final List data = jsonDecode(res.body) as List;
      return data
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .cast<Map<String, dynamic>>()
          .toList();
    } else {
      throw Exception("Failed to fetch incoming requests: ${res.statusCode} ${res.body}");
    }
  }

  void dispose() {
    _channel.sink.close();
  }
}

