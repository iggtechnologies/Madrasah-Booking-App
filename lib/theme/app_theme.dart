import 'package:flutter/material.dart';

/// Mahogany and gold theme matching the Madrasah Hamidiyah web app.
class AppColors {
  static const Color paper = Color(0xFF1C0F07);
  static const Color surface = Color(0xFF2A170B);
  static const Color ink = Color(0xFFF5E9D6);
  static const Color muted = Color(0xFFBBA288);
  static const Color line = Color(0xFF47301E);
  static const Color brand = Color(0xFFE3B043);
  static const Color brandInk = Color(0xFF2B1608);

  static const Color wood = Color(0xFF8A3A10);
  static const Color woodDeep = Color(0xFF5E2408);
  static const Color gold = Color(0xFFE9BE55);
  static const Color headerSubtitle = Color(0xFFF3DDB5);

  // Status cell colors (dark theme matching screenshots)
  static const Color okBg = Color(0xFF17382A);
  static const Color okFg = Color(0xFF9BE0B8);
  static const Color waitBg = Color(0xFF3D3010);
  static const Color waitFg = Color(0xFFF2CF7A);
  static const Color wait2Bg = Color(0xFF44250F);
  static const Color wait2Fg = Color(0xFFF6B58A);
  static const Color resBg = Color(0xFF232A55);
  static const Color resFg = Color(0xFFB9C2FF);
  static const Color blkBg = Color(0xFF262D2A);
  static const Color blkFg = Color(0xFFA7B0AB);
  static const Color badBg = Color(0xFF47191A);
  static const Color badFg = Color(0xFFF5A9A9);

  static Color statusBg(String status) {
    switch (status) {
      case 'approved':
        return okBg;
      case 'pending_admin':
        return waitBg;
      case 'pending_head':
        return wait2Bg;
      case 'reserved':
        return resBg;
      case 'blocked':
      case 'cancelled':
        return blkBg;
      case 'rejected':
        return badBg;
      default:
        return surface;
    }
  }

  static Color statusFg(String status) {
    switch (status) {
      case 'approved':
        return okFg;
      case 'pending_admin':
        return waitFg;
      case 'pending_head':
        return wait2Fg;
      case 'reserved':
        return resFg;
      case 'blocked':
      case 'cancelled':
        return blkFg;
      case 'rejected':
        return badFg;
      default:
        return muted;
    }
  }
}

ThemeData buildAppTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.paper,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.brand,
      onPrimary: AppColors.brandInk,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      error: AppColors.badFg,
      outline: AppColors.line,
    ),
    dividerColor: AppColors.line,
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      labelStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
      hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.brand, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.badFg),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.brand,
        foregroundColor: AppColors.brandInk,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.surface,
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    ),
    textTheme: const TextTheme(
      headlineSmall: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700),
      bodyMedium: TextStyle(color: AppColors.ink, fontSize: 14),
      bodySmall: TextStyle(color: AppColors.muted, fontSize: 12),
    ),
  );
}
