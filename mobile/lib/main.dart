import 'package:flutter/material.dart';
import 'screens/splash_screen.dart';

void main() {
  runApp(const FluentzApp());
}

class FluentzApp extends StatelessWidget {
  const FluentzApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SplashScreen(),
    );
  }
}

// import 'package:flutter/material.dart';

// import 'screens/assessment_welcome_screen.dart'; // <-- adjust path

// void main() {
//   runApp(const FluentzTestApp());
// }

// class FluentzTestApp extends StatelessWidget {
//   const FluentzTestApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       home: const AssessmentWelcomeScreen(
//         userId: 10, // ✅ put a real user_id from your DB
//         languageId: 1, // ✅ put a real language_id from /meta/languages
//         languageName: "English",
//       ),
//     );
//   }
// }