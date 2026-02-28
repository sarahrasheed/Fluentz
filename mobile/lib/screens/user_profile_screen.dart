import 'package:flutter/material.dart';
import '../theme/fluentz_colors.dart';

class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key, required this.user});
  final Map<String, dynamic> user;

  @override
  Widget build(BuildContext context) {
    final name = (user["name"] ?? "Unknown").toString();
    final bio = (user["bio"] ?? "").toString();

    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      appBar: AppBar(
        backgroundColor: FluentzColors.lightYellow,
        elevation: 0,
        foregroundColor: FluentzColors.navy,
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          bio.isEmpty ? "No bio yet." : bio,
          style: TextStyle(
            color: FluentzColors.navy.withOpacity(0.8),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}