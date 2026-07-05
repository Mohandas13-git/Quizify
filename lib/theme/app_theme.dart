// lib/theme/app_theme.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Core palette
  static const Color bgDeepBlack = Color(0xFF030712);
  static const Color bgDarkBlue = Color(0xFF060D20);
  static const Color bgCard = Color(0xFF0A1628);
  static const Color bgCardLight = Color(0xFF0F1E38);

  // Primary / Accent (Deep Sapphire - Enhanced Glow)
  static const Color primaryBlue = Color(0xFF1E3A8A);
  static const Color accentBlue = Color(0xFF3B82F6); // Electric Blue (Primary Glow)
  static const Color accentRoyal = Color(0xFF2563EB); // Royal Blue
  static const Color accentCyan = Color(0xFF06B6D4);   // Electric Cyan
  static const Color neonBlue = Color(0xFF60A5FA);     // Bright Sky Blue
  static const Color neonPurple = Color(0xFF0EA5E9);   // Deep Sky Blue

  // Glow colors (Enhanced for maximum sapphire radiance)
  static const Color glowBlue = Color(0x663B82F6);
  static const Color glowPurple = Color(0x662563EB);
  static const Color glowCyan = Color(0x5506B6D4);
  static const Color glowStrong = Color(0xAA3B82F6);

  // Text
  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF475569);
  static const Color textAccent = Color(0xFFBAE6FD); // Ice Blue

  // Status
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);

  // Border
  static const Color borderGlow = Color(0x443B82F6);
  static const Color borderSubtle = Color(0x1AFFFFFF);
  static const Color borderActive = Color(0xFF3B82F6);

  // Gradients
  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bgDeepBlack, bgDarkBlue, Color(0xFF0D1B3E)],
    stops: [0.0, 0.5, 1.0],
  );

  static const LinearGradient primaryButtonGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [accentBlue, primaryBlue],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0F1E38), Color(0xFF080F1F)],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2563EB), Color(0xFF3B82F6)], // Royal to Electric Blue
  );
}

class AppShadows {
  static List<BoxShadow> glowBlue = [
    const BoxShadow(color: AppColors.glowBlue, blurRadius: 20, spreadRadius: 0),
    BoxShadow(color: AppColors.glowBlue.withValues(alpha: 0.3), blurRadius: 40, spreadRadius: -5),
  ];

  static List<BoxShadow> glowPurple = [
    const BoxShadow(color: AppColors.glowPurple, blurRadius: 20, spreadRadius: 0),
    BoxShadow(color: AppColors.glowPurple.withValues(alpha: 0.3), blurRadius: 40, spreadRadius: -5),
  ];

  static List<BoxShadow> glowButton = [
    BoxShadow(color: AppColors.accentBlue.withValues(alpha: 0.5), blurRadius: 16, spreadRadius: 0, offset: const Offset(0, 4)),
    BoxShadow(color: AppColors.neonBlue.withValues(alpha: 0.3), blurRadius: 30, spreadRadius: -5),
  ];

  static List<BoxShadow> glowCard = [
    BoxShadow(color: AppColors.accentBlue.withValues(alpha: 0.15), blurRadius: 24, spreadRadius: 0),
    BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 12, spreadRadius: 2),
  ];

  static List<BoxShadow> glowInput = [
    BoxShadow(color: AppColors.accentRoyal.withValues(alpha: 0.3), blurRadius: 12, spreadRadius: 0),
  ];

  static List<BoxShadow> glowSoft = [
    const BoxShadow(color: AppColors.glowBlue, blurRadius: 30, spreadRadius: -5),
  ];
}

class AppRadius {
  static const double xs = 6.0;
  static const double sm = 10.0;
  static const double md = 14.0;
  static const double lg = 18.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double full = 100.0;
}

class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;
}

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.bgDeepBlack,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accentBlue,
        secondary: AppColors.neonBlue,
        surface: AppColors.bgCard,
        error: AppColors.error,
      ),
      textTheme: GoogleFonts.poppinsTextTheme(ThemeData.dark().textTheme).copyWith(
        displayLarge: GoogleFonts.poppins(
          fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.textPrimary,
          letterSpacing: -0.5,
        ),
        displayMedium: GoogleFonts.poppins(
          fontSize: 26, fontWeight: FontWeight.w600, color: AppColors.textPrimary,
        ),
        displaySmall: GoogleFonts.poppins(
          fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.textPrimary,
        ),
        headlineMedium: GoogleFonts.poppins(
          fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textPrimary,
        ),
        headlineSmall: GoogleFonts.poppins(
          fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary,
        ),
        bodyLarge: GoogleFonts.poppins(
          fontSize: 15, fontWeight: FontWeight.w400, color: AppColors.textPrimary,
        ),
        bodyMedium: GoogleFonts.poppins(
          fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.textSecondary,
        ),
        bodySmall: GoogleFonts.poppins(
          fontSize: 11, fontWeight: FontWeight.w400, color: AppColors.textMuted,
        ),
        labelLarge: GoogleFonts.poppins(
          fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary,
          letterSpacing: 0.5,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textPrimary,
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgCardLight.withValues(alpha: 0.6),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.borderGlow, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.accentRoyal, width: 1.5),
        ),
        hintStyle: GoogleFonts.poppins(color: AppColors.textMuted, fontSize: 13),
        labelStyle: GoogleFonts.poppins(color: AppColors.textSecondary, fontSize: 13),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          elevation: 0,
          textStyle: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.borderSubtle, thickness: 1),
    );
  }
}
