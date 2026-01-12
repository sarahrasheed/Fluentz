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
      print("WS RAW => $event"); // 🔥 مهم جدا

      final data = jsonDecode(event);

      final type = data["type"];

      // ===== Incoming request =====
      if (type == "incoming_request") {
        onIncomingRequest?.call(data);
      }

      // ===== Accept =====
      else if (type == "connection_accepted") {
        onConnectionAccepted?.call(data);
      }
    });
  }

  // ================= HTTP =================

  Future<void> sendConnectionRequest({
    required String receiverId,
    required String receiverName,
    required String targetLanguage,
  }) async {
    final res = await http.post(
      Uri.parse("$_httpBase/connection_request"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "sender_id": userId,
        "sender_name": userName,
        "receiver_id": receiverId,
        "receiver_name": receiverName,
        "target_language": targetLanguage,
      }),
    );

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception("Failed to send request");
    }
  }

  Future<void> respondToRequest(String requestId, bool accept) async {
    await http.post(
      Uri.parse("$_httpBase/connection_response"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "request_id": requestId,
        "action": accept ? "accept" : "reject",
      }),
    );
  }

  Future<List<Map<String, dynamic>>> fetchIncomingRequests() async {
    final url = Uri.parse("$_httpBase/connection_requests/$userId");
    final res = await http.get(url);

    if (res.statusCode == 200) {
      final List data = jsonDecode(res.body);
      return data
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .cast<Map<String, dynamic>>()
          .toList();
    } else {
      throw Exception("Failed to fetch incoming requests");
    }
  }

  void dispose() {
    _channel.sink.close();
  }
}
