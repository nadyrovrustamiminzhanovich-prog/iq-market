import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/theme/app_colors.dart';

/// Единая типографическая система IQ-Market на базе шрифта Inter
/// (с полной поддержкой кириллицы, казахского и уйгурского).
class AppTypography {
  /// Заголовок страницы: 24–28 px, w700
  static TextStyle pageTitle({Color? color}) => GoogleFonts.inter(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.3,
        color: color ?? AppColors.textDark,
      );

  /// Название организации: 20 px, w700
  static TextStyle organizationTitle({Color? color}) => GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.2,
        color: color ?? AppColors.textDark,
      );

  /// Заголовок карточки / секции: 18–20 px, w700
  static TextStyle cardTitle({Color? color}) => GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: color ?? AppColors.textDark,
      );

  /// Основной текст: 15–16 px, w400
  static TextStyle body({Color? color}) => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: color ?? AppColors.textDark,
      );

  /// Акцентированный основной текст: 15–16 px, w500
  static TextStyle bodyMedium({Color? color}) => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        height: 1.4,
        color: color ?? AppColors.textDark,
      );

  /// Подписи и адреса: 13–14 px, w400
  static TextStyle caption({Color? color}) => GoogleFonts.inter(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.3,
        color: color ?? AppColors.subtextLight,
      );

  /// Кнопки: 15–16 px, w600
  static TextStyle button({Color? color}) => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.2,
        color: color ?? Colors.white,
      );
}
