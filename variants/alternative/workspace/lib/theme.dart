import 'package:flutter/material.dart';

/// Hushpine palette: warm oat paper, deep pine ink, amber accent.
class HushpineColors {
  static const Color paper = Color(0xFFF7F1E6);
  static const Color card = Color(0xFFFFFBF3);
  static const Color ink = Color(0xFF1E2A25);
  static const Color pine = Color(0xFF24523F);
  static const Color pineSoft = Color(0xFFDDE9DF);
  static const Color amber = Color(0xFFC46A1B);
  static const Color amberSoft = Color(0xFFFBE7CF);
  static const Color rose = Color(0xFFB3453B);
  static const Color roseSoft = Color(0xFFF9DDD8);
  static const Color muted = Color(0xFF68736B);
  static const Color line = Color(0xFFE4D9C3);
}

ThemeData hushpineTheme() {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: HushpineColors.pine,
    brightness: Brightness.light,
  ).copyWith(
    primary: HushpineColors.pine,
    surface: HushpineColors.paper,
    onSurface: HushpineColors.ink,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: HushpineColors.paper,
    // The app's bundled typeface is the open-licensed Roboto that ships with
    // the Flutter SDK; tests and desktop builds resolve it from the manifest.
    fontFamily: 'Roboto',
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w800,
        color: HushpineColors.ink,
        letterSpacing: -0.4,
      ),
      titleLarge: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: HushpineColors.ink),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: HushpineColors.ink),
      bodyLarge: TextStyle(fontSize: 15, height: 1.35, color: HushpineColors.ink),
      bodyMedium: TextStyle(fontSize: 14, height: 1.35, color: HushpineColors.ink),
      bodySmall: TextStyle(fontSize: 12.5, height: 1.3, color: HushpineColors.muted),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: HushpineColors.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: HushpineColors.ink,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: HushpineColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: HushpineColors.line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: HushpineColors.pine,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: HushpineColors.pine,
        minimumSize: const Size(0, 46),
        side: const BorderSide(color: HushpineColors.pine, width: 1.3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: HushpineColors.card,
      labelStyle: const TextStyle(color: HushpineColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HushpineColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HushpineColors.pine, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HushpineColors.rose, width: 1.4),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HushpineColors.rose, width: 1.6),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: HushpineColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titleTextStyle: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: HushpineColors.ink,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: HushpineColors.ink,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: HushpineColors.card,
      indicatorColor: HushpineColors.pineSoft,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500,
          color: HushpineColors.ink,
        ),
      ),
    ),
  );
}

/// Roboto (Apache-2.0) is bundled under `assets/fonts/` and registered in
/// pubspec.yaml, so text renders the same in widget tests and on device. The
/// app has no runtime font downloads.
Future<void> loadHushpineFonts() async {}
