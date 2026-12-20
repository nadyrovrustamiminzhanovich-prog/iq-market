import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/theme/app_theme.dart';
import 'package:iqmarket/theme/app_typography.dart';
import 'package:iqmarket/theme/taxi_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('AppColors matches unified design palette', () {
    expect(AppColors.primary, const Color(0xFF2864E8));
    expect(AppColors.bgLight, const Color(0xFFF4F7FC));
    expect(AppColors.surfaceLight, const Color(0xFFFFFFFF));
    expect(AppColors.cardBgLight, const Color(0xFFFFFFFF));
    expect(AppColors.textDark, const Color(0xFF172033));
    expect(AppColors.subtextLight, const Color(0xFF667085));
    expect(AppColors.success, const Color(0xFF16A879));

    expect(AppColors.catCafe, const Color(0xFFF2A04B));
    expect(AppColors.catMedicine, const Color(0xFF16A879));
    expect(AppColors.catAutoServices, const Color(0xFF6866D9));
    expect(AppColors.catMasters, const Color(0xFF3989DF));
    expect(AppColors.catEmergency, const Color(0xFFE45F7C));
    expect(AppColors.catHotSprings, const Color(0xFF18A9B8));
  });

  test('AppTheme.lightTheme and TaxiTheme light use unified palette', () {
    ThemeData? theme;
    runZonedGuarded(() {
      theme = AppTheme.lightTheme;
    }, (error, stack) {
      if (!error.toString().contains('GoogleFonts.config.allowRuntimeFetching')) {
        Error.throwWithStackTrace(error, stack);
      }
    });
    expect(theme!.colorScheme.primary, const Color(0xFF2864E8));
    expect(theme!.scaffoldBackgroundColor, const Color(0xFFF4F7FC));
    expect(theme!.colorScheme.surface, const Color(0xFFFFFFFF));
    expect(theme!.colorScheme.onSurface, const Color(0xFF172033));

    final lightMap = AppTheme.homeThemes['Light']!;
    expect(lightMap['primary'], const Color(0xFF2864E8));
    expect(lightMap['background'], const Color(0xFFF4F7FC));
    expect(lightMap['surface'], const Color(0xFFFFFFFF));
    expect(lightMap['text'], const Color(0xFF172033));
    expect(lightMap['subtext'], const Color(0xFF667085));

    final taxiLight = TaxiTheme(false);
    expect(taxiLight.primary, const Color(0xFF2864E8));
    expect(taxiLight.bg, const Color(0xFFF4F7FC));
    expect(taxiLight.card, const Color(0xFFFFFFFF));
    expect(taxiLight.text, const Color(0xFF172033));
    expect(taxiLight.sub, const Color(0xFF667085));
    expect(taxiLight.accent, const Color(0xFF2864E8));
  });

  test('Six DirectorySection categories use exact individual colors', () {
    final expected = {
      DirectorySection.cafe: const Color(0xFFF2A04B),
      DirectorySection.medicine: const Color(0xFF16A879),
      DirectorySection.autoServices: const Color(0xFF6866D9),
      DirectorySection.masters: const Color(0xFF3989DF),
      DirectorySection.emergency: const Color(0xFFE45F7C),
      DirectorySection.hotSprings: const Color(0xFF18A9B8),
    };

    for (final entry in expected.entries) {
      expect(entry.key.accentColor, entry.value,
          reason: '${entry.key} accentColor mismatch');
      expect(DirectorySectionIcon.gradientFor(entry.key).last, entry.value,
          reason: '${entry.key} icon gradient last color mismatch');
    }
  });

  test('AppTypography matches recommended hierarchy sizes and weights', () {
    TextStyle? pageTitle, orgTitle, cardTitle, body, bodyMed, caption, btn;
    runZonedGuarded(() {
      pageTitle = AppTypography.pageTitle();
      orgTitle = AppTypography.organizationTitle();
      cardTitle = AppTypography.cardTitle();
      body = AppTypography.body();
      bodyMed = AppTypography.bodyMedium();
      caption = AppTypography.caption();
      btn = AppTypography.button();
    }, (error, stack) {
      if (!error.toString().contains('GoogleFonts.config.allowRuntimeFetching')) {
        Error.throwWithStackTrace(error, stack);
      }
    });

    expect(pageTitle!.fontSize, inInclusiveRange(24, 28));
    expect(pageTitle!.fontWeight, FontWeight.w700);
    expect(orgTitle!.fontSize, 20);
    expect(orgTitle!.fontWeight, FontWeight.w700);
    expect(cardTitle!.fontSize, inInclusiveRange(18, 20));
    expect(cardTitle!.fontWeight, FontWeight.w700);
    expect(body!.fontSize, inInclusiveRange(15, 16));
    expect(body!.fontWeight, FontWeight.w400);
    expect(bodyMed!.fontSize, inInclusiveRange(15, 16));
    expect(bodyMed!.fontWeight, FontWeight.w500);
    expect(caption!.fontSize, inInclusiveRange(13, 14));
    expect(caption!.fontWeight, FontWeight.w400);
    expect(btn!.fontSize, inInclusiveRange(15, 16));
    expect(btn!.fontWeight, FontWeight.w600);
  });
}
