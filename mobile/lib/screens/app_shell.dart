import 'package:flutter/material.dart';
import '../theme/fluentz_colors.dart';

import 'home_screen.dart';
import 'chat.dart'; // ✅ contains ChatScreen
import 'scenarios_screen.dart';
import 'challenges_screen.dart';
import 'games_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.userId});
  final int userId;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(userId: widget.userId), // Home tab
      ChatScreen(currentUserId: widget.userId.toString()), // ✅ Chats tab
      const ScenariosScreen(),
      const ChallengesScreen(),
      const GamesScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages), // keeps state ✅
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        selectedItemColor: FluentzColors.navy,
        unselectedItemColor: FluentzColors.navy.withOpacity(0.45),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.forum_outlined), label: "Chats"),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: "Scenarios"),
          BottomNavigationBarItem(icon: Icon(Icons.calendar_month_outlined), label: "Challenges"),
          BottomNavigationBarItem(icon: Icon(Icons.sports_esports_outlined), label: "Games"),
        ],
      ),
    );
  }
}