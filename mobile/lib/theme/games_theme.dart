import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF233B62);
  static const Color yellow = Color(0xFFFCCB4C);
  static const Color coral = Color(0xFFFC7067);
  static const Color purple = Color(0xFF9B9DE8);
  static const Color teal = Color(0xFF85D5E0);
  static const Color background = Color(0xFFFDF6E7);

  static ThemeData lightTheme = ThemeData(
    scaffoldBackgroundColor: background,
    primaryColor: primary,
    colorScheme: const ColorScheme.light(
      primary: primary,
      secondary: yellow,
      error: coral,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: yellow,
        foregroundColor: primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    ),
    cardColor: Colors.white,
  );
}