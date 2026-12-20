import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/theme/app_typography.dart';

class AppTheme {
  static ThemeData get lightTheme {
    final baseText = GoogleFonts.interTextTheme();
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        surface: AppColors.surfaceLight,
        onSurface: AppColors.textDark,
        surfaceContainerHighest: AppColors.bgLight,
      ),
      scaffoldBackgroundColor: AppColors.bgLight,
      textTheme: baseText.copyWith(
        headlineMedium: AppTypography.pageTitle(),
        titleLarge: AppTypography.organizationTitle(),
        titleMedium: AppTypography.cardTitle(),
        bodyLarge: GoogleFonts.inter(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          height: 1.45,
          color: AppColors.textDark,
        ),
        bodyMedium: AppTypography.body(),
        bodySmall: AppTypography.caption(),
        labelLarge: AppTypography.button(color: AppColors.textDark),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: AppColors.textDark),
        titleTextStyle: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.textDark,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          textStyle: AppTypography.button(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          textStyle: AppTypography.button(color: AppColors.primary),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: AppTypography.button(color: AppColors.primary),
        ),
      ),
    );
  }

  static Map<String, Map<String, dynamic>> get homeThemes {
    return {
      'Light': {
        'primary': AppColors.primary,
        'background': AppColors.bgLight,
        'surface': AppColors.surfaceLight,
        'text': AppColors.textDark,
        'subtext': AppColors.subtextLight,
        'grad': [AppColors.primary, AppColors.primaryDark]
      },
      'Dark': {
        'primary': AppColors.primary,
        'background': const Color(0xFF0F172A),
        'surface': const Color(0xFF1E293B),
        'text': const Color(0xFFF8FAFC),
        'subtext': const Color(0xFFCBD5E1),
        'grad': [const Color(0xFF0F172A), const Color(0xFF1E293B)]
      },
    };
  }
}
