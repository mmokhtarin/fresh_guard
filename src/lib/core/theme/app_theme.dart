import 'package:flutter/material.dart';

/// Material Design 3 theme and WCAG 2.2 AA colour palette matching Hi-Fi design (NFR-SUS-02).
class AppTheme {
  AppTheme._();

  // Brand & Surface Colours
  static const Color primaryNavy = Color(0xFF0D1B2A);
  static const Color accentAqua = Color(0xFF149689);
  static const Color accentTeal = accentAqua; // Alias for existing references
  static const Color brightMint = Color(0xFF38D3B9);
  static const Color deepTeal = Color(0xFF0B6B61);
  static const Color surfaceLight = Color(0xFFF4F7FA);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color inputSurface = Color(0xFFFAFBFD);
  static const Color infoSurface = Color(0xFFF0F6F9);
  static const Color tabTrack = Color(0xFFE4ECF2);
  static const Color secondaryText = Color(0xFF4A5D70);
  static const Color headerSubtitle = Color(0xFFB8C9D9);
  static const Color cardBorder = Color(0xFFD6E0EA);
  static const Color inputBorder = Color(0xFFB6C6D6);

  // Status Colours
  static const Color statusCritical = Color(0xFF991B1B);
  static const Color statusCriticalBorder = Color(0xFFDC2626);
  static const Color statusCriticalBg = Color(0xFFFEF2F2);
  static const Color statusCriticalBadgeBg = Color(0xFFFEE2E2);

  static const Color statusWarning = Color(0xFF92400E);
  static const Color statusWarningBorder = Color(0xFFD97706);
  static const Color statusWarningBg = Color(0xFFFFFBEB);
  static const Color statusWarningBadgeBg = Color(0xFFFEF3C7);

  static const Color statusNormal = Color(0xFF166534);
  static const Color statusNormalBg = Color(0xFFDCFCE7);

  static const Color stockSavedText = Color(0xFF1F4E4A);
  static const Color stockSavedBg = Color(0xFFE8F7F4);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryNavy,
        primary: primaryNavy,
        secondary: accentAqua,
        surface: surfaceLight,
        error: statusCriticalBorder,
      ),
      scaffoldBackgroundColor: surfaceLight,
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryNavy,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: cardSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: cardBorder),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: primaryNavy,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: cardBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputSurface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: accentAqua, width: 1.5),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inputBorder),
        ),
      ),
    );
  }
}
