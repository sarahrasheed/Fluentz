import 'package:flutter/material.dart';
import '../theme/fluentz_colors.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      appBar: AppBar(
        backgroundColor: FluentzColors.lightYellow,
        elevation: 0,
                title: Row(
          children: [
            Image.asset(
              "assets/images/fluentz_logo.png",
              width: 26,
              height: 26,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            const Text("Games", style: TextStyle(fontWeight: FontWeight.w900)),
          ],
        ),
      ),
      body: const Center(child: Text("Games (Coming Soon)")),
    );
  }
}