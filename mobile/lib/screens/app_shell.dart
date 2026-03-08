import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/fluentz_colors.dart';

import 'home_screen.dart';
import 'chat.dart';
import 'scenarios_screen.dart';
import 'daily_challenge_screen.dart';
import 'games_home_screen.dart'; // ✅ use this instead of games_screen.dart

import '../providers/daily_challenge_provider.dart';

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
      HomeScreen(userId: widget.userId),

      ChatScreen(currentUserId: widget.userId.toString()),

      const ScenariosScreen(),

      ChangeNotifierProvider(
        create: (_) => DailyChallengeProvider(userId: widget.userId.toString())
          ..loadChallenge(),
        child: const DailyChallengeScreen(),
      ),

      GamesHomeScreen(userId: widget.userId.toString()), // ✅ updated here
    ];

    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      extendBody: true,
      body: IndexedStack(index: _index, children: pages),

      bottomNavigationBar: SafeArea(
        top: false,
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _index,
          onTap: (i) => setState(() => _index = i),
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedItemColor: FluentzColors.navy,
          unselectedItemColor: FluentzColors.navy.withOpacity(0.42),
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
          items: [
            _item(
              label: "Home",
              active: PhosphorIconsBold.house,
              inactive: PhosphorIconsRegular.house,
              idx: 0,
            ),
            _item(
              label: "Chats",
              active: PhosphorIconsBold.chatsCircle,
              inactive: PhosphorIconsRegular.chatsCircle,
              idx: 1,
            ),
            _item(
              label: "Scenarios",
              active: PhosphorIconsBold.usersThree,
              inactive: PhosphorIconsRegular.usersThree,
              idx: 2,
            ),
            _item(
              label: "Challenges",
              active: PhosphorIconsBold.calendarCheck,
              inactive: PhosphorIconsRegular.calendarCheck,
              idx: 3,
            ),
            _item(
              label: "Games",
              active: PhosphorIconsBold.gameController,
              inactive: PhosphorIconsRegular.gameController,
              idx: 4,
            ),
          ],
        ),
      ),
    );
  }

  BottomNavigationBarItem _item({
    required String label,
    required IconData active,
    required IconData inactive,
    required int idx,
  }) {
    final selected = _index == idx;
    return BottomNavigationBarItem(
      label: label,
      icon: Icon(selected ? active : inactive, size: 24),
      activeIcon: Icon(active, size: 24),
    );
  }
}