class Connection {
  final String userId;
  final String userName;

  Connection({
    required this.userId,
    required this.userName,
  });

  factory Connection.fromJson(Map<String, dynamic> json) {
    return Connection(
      userId: json["user_id"],
      userName: json["user_name"],
    );
  }
}