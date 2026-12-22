import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Design tokens from Refdoc/KarigarConnect_ClaudeCode_BuildPlan.md Phase 2.
class KColors {
  static const terracotta = Color(0xFF8B3A0F);
  static const sand = Color(0xFFF4EDE4);
  static const charcoal = Color(0xFF1F2430);
  static const ochre = Color(0xFFC9922E);
  static const sage = Color(0xFF6B8E6B);
  static const brickRed = Color(0xFFA6432C);
}

ThemeData buildKarigarTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: KColors.terracotta,
      primary: KColors.terracotta,
      secondary: KColors.ochre,
      surface: KColors.sand,
      error: KColors.brickRed,
    ),
    scaffoldBackgroundColor: KColors.sand,
    textTheme: GoogleFonts.interTextTheme().copyWith(
      displayLarge: GoogleFonts.lora(fontWeight: FontWeight.w700, color: KColors.charcoal),
      headlineLarge: GoogleFonts.lora(fontWeight: FontWeight.w700, color: KColors.charcoal),
      headlineMedium: GoogleFonts.lora(fontWeight: FontWeight.w600, color: KColors.charcoal),
      titleLarge: GoogleFonts.lora(fontWeight: FontWeight.w600, color: KColors.charcoal),
      bodyLarge: GoogleFonts.inter(color: KColors.charcoal),
      bodyMedium: GoogleFonts.inter(color: KColors.charcoal),
    ),
  );
  return base.copyWith(
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: KColors.terracotta,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        textStyle: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
  );
}
