import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// ─────────────────────────────────────────────────────────────────
///  IQ-Market Design Tokens (Design System)
///  Единая палитра цветов, скруглений, теней и тактильного отклика.
/// ─────────────────────────────────────────────────────────────────

class AppColors {
  // ── Основные брендовые цвета ───────────────────────────────────
  static const Color primary = Color(0xFF2864E8);
  static const Color primaryDark = Color(0xFF1E52C7);
  static const Color primaryLight = Color(0xFFEEF3FD);
  static const Color primaryBorder = Color(0xFFD4E1FA);

  // ── Градиенты ───────────────────────────────────────────────────
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1E52C7), Color(0xFF2864E8)],
  );

  static const LinearGradient darkGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
  );

  // ── Семантические цвета ─────────────────────────────────────────
  static const Color success = Color(0xFF16A879);
  static const Color successGreen = Color(0xFF16A879);
  static const Color successLight = Color(0xFFEAF8F3);
  static const Color successBorder = Color(0xFFB7EAD9);

  // ── Индивидуальные цвета категорий («Полезное рядом») ─────────
  static const Color catCafe = Color(0xFFF2A04B);
  static const Color catMedicine = Color(0xFF16A879);
  static const Color catAutoServices = Color(0xFF6866D9);
  static const Color catMasters = Color(0xFF3989DF);
  static const Color catEmergency = Color(0xFFE45F7C);
  static const Color catHotSprings = Color(0xFF18A9B8);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFFFBEB);
  static const Color warningBorder = Color(0xFFFDE68A);

  static const Color danger = Color(0xFFE11D48);
  static const Color dangerAlt = Color(0xFFEF4444);
  static const Color dangerLight = Color(0xFFFFF1F2);
  static const Color dangerBorder = Color(0xFFFFE4E6);

  // ── Поверхности и фоны (Light & Dark) ───────────────────────────
  static const Color bgLight = Color(0xFFF4F7FC);
  static const Color bgDark = Color(0xFF0B1120);

  static const Color surfaceLight = Colors.white;
  static const Color surfaceDark = Color(0xFF1E293B);

  static const Color cardBgLight = Color(0xFFFFFFFF);
  static const Color cardBgDark = Color(0xFF0F172A);

  static const Color textDark = Color(0xFF172033);
  static const Color textLight = Color(0xFFF8FAFC);

  static const Color subtextLight = Color(0xFF667085);
  static const Color subtextDark = Color(0xFF94A3B8);

  static const Color borderLight = Color(0xFFE4E9F2);
  static const Color borderDark = Color(0xFF334155);

  // ── Удобные геттеры в зависимости от темы ────────────────────────
  static Color bg(bool isDark) => isDark ? bgDark : bgLight;
  static Color surface(bool isDark) => isDark ? surfaceDark : surfaceLight;
  static Color cardBg(bool isDark) => isDark ? cardBgDark : cardBgLight;
  static Color text(bool isDark) => isDark ? textLight : textDark;
  static Color subtext(bool isDark) => isDark ? subtextDark : subtextLight;
  static Color border(bool isDark) => isDark ? borderDark : borderLight;
}

class AppRadius {
  static const BorderRadius card = BorderRadius.all(Radius.circular(20));
  static const BorderRadius cardLg = BorderRadius.all(Radius.circular(24));
  static const BorderRadius sheet = BorderRadius.vertical(top: Radius.circular(28));
  static const BorderRadius button = BorderRadius.all(Radius.circular(14));
  static const BorderRadius buttonLg = BorderRadius.all(Radius.circular(16));
  static const BorderRadius pill = BorderRadius.all(Radius.circular(25));
  static const BorderRadius badge = BorderRadius.all(Radius.circular(8));
  static const BorderRadius input = BorderRadius.all(Radius.circular(14));
}

class AppShadows {
  static List<BoxShadow> card(bool isDark) => [
    BoxShadow(
      color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> sheet(bool isDark) => [
    BoxShadow(
      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.15),
      blurRadius: 25,
      offset: const Offset(0, -5),
    ),
  ];

  static List<BoxShadow> button(Color color) => [
    BoxShadow(
      color: color.withValues(alpha: 0.25),
      blurRadius: 10,
      offset: const Offset(0, 3),
    ),
  ];
}

class AppHaptics {
  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();
  static void selection() => HapticFeedback.selectionClick();
}
