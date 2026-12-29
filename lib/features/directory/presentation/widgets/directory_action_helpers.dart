import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';

class DirectoryActionHelpers {
  static String _lang() {
    try {
      return StorageService.getString('app_lang') ?? 'Русский';
    } catch (_) {
      return 'Русский';
    }
  }
  static String normalizeKzPhoneForCall(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    // Короткие экстренные номера (101, 102, 103, 104, 112) оставляем как есть
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.length <= 5) return digits;
    if (digits.length == 11 && digits.startsWith('8')) {
      return '+7${digits.substring(1)}';
    }
    if (digits.length == 11 && digits.startsWith('7')) {
      return '+$digits';
    }
    if (digits.length == 10) {
      return '+7$digits';
    }
    return trimmed.startsWith('+') ? '+$digits' : digits;
  }

  static String normalizeKzPhoneForWhatsApp(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11 && digits.startsWith('8')) {
      return '7${digits.substring(1)}';
    }
    if (digits.length == 10) {
      return '7$digits';
    }
    return digits;
  }

  static Future<void> callPhone(BuildContext context, String rawPhone) async {
    AppHaptics.light();
    final phone = normalizeKzPhoneForCall(rawPhone);
    if (phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        _copyFallback(context, phone, '${TranslationService.t('dir_copy_dialer_err', _lang())}$phone');
      }
    } catch (_) {
      if (context.mounted) {
        _copyFallback(context, phone, '${TranslationService.t('dir_copy_phone', _lang())}$phone');
      }
    }
  }

  static Future<void> callPhones(
    BuildContext context,
    List<String> phones, {
    String? lang,
  }) async {
    final unique = <String>[];
    for (final raw in phones) {
      final t = raw.trim();
      if (t.isNotEmpty && !unique.contains(t)) unique.add(t);
    }
    if (unique.isEmpty) return;
    if (unique.length == 1) {
      await callPhone(context, unique.first);
      return;
    }
    AppHaptics.light();
    final resolvedLang = lang ?? _lang();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  TranslationService.t('dir_call', resolvedLang),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF172033),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              for (final number in unique)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.pop(ctx);
                        callPhone(context, number);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F1FE),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: const Color(0xFFC7DCFD),
                                ),
                              ),
                              child: const Icon(
                                Icons.call_rounded,
                                size: 19,
                                color: Color(0xFF2563EB),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                number,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF172033),
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: Color(0xFF94A3B8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> openWhatsApp(
    BuildContext context,
    String rawPhone, {
    String? title,
    String? customMessage,
  }) async {
    AppHaptics.light();
    final waDigits = normalizeKzPhoneForWhatsApp(rawPhone);
    if (waDigits.isEmpty) return;
    final String text;
    if (customMessage != null && customMessage.trim().isNotEmpty) {
      text = Uri.encodeComponent(customMessage.trim());
    } else if (title != null && title.isNotEmpty) {
      text = Uri.encodeComponent(
          'Здравствуйте! Пишу вам из приложения IQ-Market по поводу «$title».');
    } else {
      text = '';
    }
    final url = text.isNotEmpty
        ? 'https://wa.me/$waDigits?text=$text'
        : 'https://wa.me/$waDigits';
    final uri = Uri.parse(url);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        _copyFallback(context, rawPhone, TranslationService.t('dir_copy_wa_err', _lang()));
      }
    } catch (_) {
      if (context.mounted) {
        _copyFallback(context, rawPhone, '${TranslationService.t('dir_copy_phone', _lang())}$rawPhone');
      }
    }
  }

  static String? extractHttpUrl(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return null;
    final match = RegExp(r'https?://\S+').firstMatch(trimmed);
    return match?.group(0);
  }

  static Future<void> open2Gis(
    BuildContext context, {
    String? customUrl,
    required String query,
  }) async {
    AppHaptics.light();
    final extracted = extractHttpUrl(customUrl);
    final Uri uri = extracted != null
        ? Uri.parse(extracted)
        : Uri.parse('https://2gis.kz/search/${Uri.encodeComponent(query)}');
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        _copyFallback(context, extracted ?? query, TranslationService.t('dir_copy_2gis_err', _lang()));
      }
    } catch (_) {
      if (context.mounted) {
        _copyFallback(context, extracted ?? query, '${TranslationService.t('dir_copy_value', _lang())}${extracted ?? query}');
      }
    }
  }

  static Future<void> openInstagram(BuildContext context, String raw) async {
    final extracted = extractHttpUrl(raw);
    final handle = raw.trim().replaceAll('@', '').replaceAll(' ', '');
    final url = extracted ?? 'https://www.instagram.com/$handle/';
    await openExternalLink(context, url);
  }

  static Future<void> openTikTok(BuildContext context, String raw) async {
    final extracted = extractHttpUrl(raw);
    final handle = raw.trim().replaceAll('@', '').replaceAll(' ', '');
    final url = extracted ?? 'https://www.tiktok.com/@$handle';
    await openExternalLink(context, url);
  }

  static Future<void> openExternalLink(BuildContext context, String rawUrl) async {
    AppHaptics.light();
    final extracted = extractHttpUrl(rawUrl);
    if (extracted == null) {
      if (context.mounted) {
        _copyFallback(context, rawUrl, TranslationService.t('dir_copy_link', _lang()));
      }
      return;
    }
    try {
      final ok = await launchUrl(
        Uri.parse(extracted),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && context.mounted) {
        _copyFallback(context, extracted, '${TranslationService.t('dir_copy_link_val', _lang())}$extracted');
      }
    } catch (_) {
      if (context.mounted) {
        _copyFallback(context, extracted, '${TranslationService.t('dir_copy_link_val', _lang())}$extracted');
      }
    }
  }

  static void copyText(BuildContext context, String text, String message) {
    AppHaptics.selection();
    _copyFallback(context, text, message);
  }

  static void _copyFallback(BuildContext context, String value, String message) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  static String capitalizeFirst(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return trimmed;
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        trimmed.startsWith('@') ||
        trimmed.startsWith('+')) {
      return trimmed;
    }
    final firstCodePoint = trimmed.runes.first;
    final firstChar = String.fromCharCode(firstCodePoint);
    final rest = trimmed.substring(firstChar.length);
    return '${firstChar.toUpperCase()}$rest';
  }

  static String formatTenge(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final posFromEnd = s.length - i;
      buf.write(s[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buf.write(' ');
      }
    }
    return '${buf.toString()} ₸';
  }
}

class CapitalizeFirstLetterFormatter extends TextInputFormatter {
  const CapitalizeFirstLetterFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;

    final firstNonWs = RegExp(r'\S').firstMatch(text);
    if (firstNonWs == null) return newValue;

    final idx = firstNonWs.start;
    final tail = text.substring(idx);
    final lowerTail = tail.toLowerCase();
    if (lowerTail.startsWith('http://') ||
        lowerTail.startsWith('https://') ||
        tail.startsWith('@') ||
        tail.startsWith('+')) {
      return newValue;
    }

    final firstCodePoint = tail.runes.first;
    final firstChar = String.fromCharCode(firstCodePoint);
    final upperChar = firstChar.toUpperCase();
    if (firstChar == upperChar) return newValue;

    final updated =
        '${text.substring(0, idx)}$upperChar${text.substring(idx + firstChar.length)}';
    final lengthDiff = updated.length - text.length;
    final base = (newValue.selection.baseOffset + lengthDiff)
        .clamp(0, updated.length);
    final extent = (newValue.selection.extentOffset + lengthDiff)
        .clamp(0, updated.length);

    return newValue.copyWith(
      text: updated,
      selection: TextSelection(baseOffset: base, extentOffset: extent),
      composing: TextRange.empty,
    );
  }
}

/// Результат вычисления текущего статуса работы организации по графику.
class DirectoryOpenStatus {
  /// `true` — открыто, `false` — закрыто, `null` — график не указан или не распознан.
  final bool? isOpen;
  final bool is24Hours;
  final bool isOnBreak;
  final String? closesAt;
  final String? opensAt;
  final String? breakStartsAt;
  final String? breakEndsAt;

  const DirectoryOpenStatus({
    required this.isOpen,
    required this.is24Hours,
    this.isOnBreak = false,
    this.closesAt,
    this.opensAt,
    this.breakStartsAt,
    this.breakEndsAt,
  });
}

/// Утилиты форматирования и разбора компактного графика работы (`Ежедневно, 09:00 – 22:00`).
extension DirectoryScheduleHelpers on DirectoryActionHelpers {
  static const List<String> shortWeekdaysRu = [
    'Пн',
    'Вт',
    'Ср',
    'Чт',
    'Пт',
    'Сб',
    'Вс',
  ];

  static String formatTimeOfDay(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Автоматически определяет статус «Открыто» / «Закрыто» / «24/7»
  /// по указанному владельцем графику работы.
  static DirectoryOpenStatus evaluateOpenStatus(
    String workingHours, {
    bool is24Hours = false,
    DateTime? now,
  }) {
    final trimmed = workingHours.trim();
    final lower = trimmed.toLowerCase();

    if (is24Hours ||
        lower.contains('24/7') ||
        lower.contains('круглосуточно') ||
        lower.contains('тәулік бойы') ||
        lower.contains('24 сағ') ||
        lower.contains('24 саат')) {
      return const DirectoryOpenStatus(isOpen: true, is24Hours: true);
    }

    if (trimmed.isEmpty) {
      return const DirectoryOpenStatus(isOpen: null, is24Hours: false);
    }

    final dt = now ?? DateTime.now();
    final nowMin = dt.hour * 60 + dt.minute;
    final prevWeekday = dt.weekday == 1 ? 7 : dt.weekday - 1;
    final parsed = parseSchedule(trimmed);

    if (parsed.open != null && parsed.close != null) {
      final open = parsed.open!;
      final close = parsed.close!;
      final openMin = open.hour * 60 + open.minute;
      final closeMin = close.hour * 60 + close.minute;

      if (openMin == closeMin) {
        return const DirectoryOpenStatus(isOpen: true, is24Hours: true);
      }

      final effectiveCloseMin = closeMin == 0 ? 1440 : closeMin;
      final bool isInWorkingWindow;
      if (openMin < effectiveCloseMin) {
        isInWorkingWindow = parsed.days.contains(dt.weekday) &&
            nowMin >= openMin &&
            nowMin < effectiveCloseMin;
      } else {
        // График через полночь, например 18:00 – 03:00
        isInWorkingWindow =
            (parsed.days.contains(dt.weekday) && nowMin >= openMin) ||
                (parsed.days.contains(prevWeekday) && nowMin < closeMin);
      }

      bool isInBreakWindow = false;
      final breakStartStr = parsed.breakStart != null
          ? formatTimeOfDay(parsed.breakStart!)
          : null;
      final breakEndStr = parsed.breakEnd != null
          ? formatTimeOfDay(parsed.breakEnd!)
          : null;
      if (isInWorkingWindow &&
          parsed.breakStart != null &&
          parsed.breakEnd != null) {
        final bsMin =
            parsed.breakStart!.hour * 60 + parsed.breakStart!.minute;
        final beMin = parsed.breakEnd!.hour * 60 + parsed.breakEnd!.minute;
        if (bsMin != beMin) {
          final effectiveBeMin = beMin == 0 ? 1440 : beMin;
          if (bsMin < effectiveBeMin) {
            isInBreakWindow = nowMin >= bsMin && nowMin < effectiveBeMin;
          } else {
            // Перерыв через полночь, например 23:30 – 00:30
            isInBreakWindow = nowMin >= bsMin || nowMin < beMin;
          }
        }
      }

      return DirectoryOpenStatus(
        isOpen: isInWorkingWindow && !isInBreakWindow,
        is24Hours: false,
        isOnBreak: isInBreakWindow,
        closesAt: formatTimeOfDay(close),
        opensAt: isInBreakWindow ? breakEndStr : formatTimeOfDay(open),
        breakStartsAt: breakStartStr,
        breakEndsAt: breakEndStr,
      );
    }

    // Фолбэк для короткого формата вроде «до 22:00»
    final untilMatch =
        RegExp(r'до\s*(\d{1,2}):(\d{2})', caseSensitive: false).firstMatch(trimmed);
    if (untilMatch != null) {
      final h = int.tryParse(untilMatch.group(1)!) ?? -1;
      final m = int.tryParse(untilMatch.group(2)!) ?? -1;
      if (h >= 0 && h < 24 && m >= 0 && m < 60) {
        final closeMin = h * 60 + m;
        final effectiveCloseMin = closeMin == 0 ? 1440 : closeMin;
        final isOpenNow =
            parsed.days.contains(dt.weekday) && nowMin < effectiveCloseMin;
        return DirectoryOpenStatus(
          isOpen: isOpenNow,
          is24Hours: false,
          closesAt: formatTimeOfDay(TimeOfDay(hour: h, minute: m)),
        );
      }
    }

    return const DirectoryOpenStatus(isOpen: null, is24Hours: false);
  }

  static String formatSchedule(
    Set<int> days,
    TimeOfDay? open,
    TimeOfDay? close, {
    TimeOfDay? breakStart,
    TimeOfDay? breakEnd,
  }) {
    if (open == null || close == null || days.isEmpty) return '';
    final sorted = days.where((d) => d >= 1 && d <= 7).toSet().toList()..sort();
    if (sorted.isEmpty) return '';

    final String daysLabel;
    if (sorted.length == 7) {
      daysLabel = 'Ежедневно';
    } else if (sorted.length >= 3 &&
        sorted.last - sorted.first == sorted.length - 1) {
      daysLabel =
          '${shortWeekdaysRu[sorted.first - 1]}–${shortWeekdaysRu[sorted.last - 1]}';
    } else {
      daysLabel = sorted.map((d) => shortWeekdaysRu[d - 1]).join(', ');
    }
    final base =
        '$daysLabel, ${formatTimeOfDay(open)} – ${formatTimeOfDay(close)}';
    if (breakStart != null &&
        breakEnd != null &&
        (breakStart.hour != breakEnd.hour ||
            breakStart.minute != breakEnd.minute)) {
      return '$base, перерыв ${formatTimeOfDay(breakStart)} – ${formatTimeOfDay(breakEnd)}';
    }
    return base;
  }

  static ({
    Set<int> days,
    TimeOfDay? open,
    TimeOfDay? close,
    TimeOfDay? breakStart,
    TimeOfDay? breakEnd,
  }) parseSchedule(
    String raw,
  ) {
    final text = raw.trim();
    String mainText = text;
    TimeOfDay? breakStart;
    TimeOfDay? breakEnd;

    final breakRegex = RegExp(
      r'(?:перерыв|обед|түскі\s+үзіліс|үзіліс|дәм\s+елиш|break)\s*(?:с\s*)?(\d{1,2}):(\d{2})\s*(?:[–\-—]|до)\s*(\d{1,2}):(\d{2})',
      caseSensitive: false,
    );
    final breakMatch = breakRegex.firstMatch(text);
    if (breakMatch != null) {
      final bh1 = int.tryParse(breakMatch.group(1)!) ?? -1;
      final bm1 = int.tryParse(breakMatch.group(2)!) ?? -1;
      final bh2 = int.tryParse(breakMatch.group(3)!) ?? -1;
      final bm2 = int.tryParse(breakMatch.group(4)!) ?? -1;
      final validStart = bh1 >= 0 && bh1 < 24 && bm1 >= 0 && bm1 < 60;
      final validEnd = bh2 >= 0 && bh2 < 24 && bm2 >= 0 && bm2 < 60;
      if (validStart && validEnd) {
        final startMin = bh1 * 60 + bm1;
        final endMin = bh2 * 60 + bm2;
        if (startMin != endMin) {
          breakStart = TimeOfDay(hour: bh1, minute: bm1);
          breakEnd = TimeOfDay(hour: bh2, minute: bm2);
        }
        mainText = text.replaceFirst(breakMatch.group(0)!, ' ');
      }
    }

    final timeMatches = RegExp(r'(\d{1,2}):(\d{2})').allMatches(mainText).toList();
    TimeOfDay? open;
    TimeOfDay? close;
    if (timeMatches.isNotEmpty) {
      final h = int.tryParse(timeMatches[0].group(1)!) ?? 0;
      final m = int.tryParse(timeMatches[0].group(2)!) ?? 0;
      if (h >= 0 && h < 24 && m >= 0 && m < 60) {
        open = TimeOfDay(hour: h, minute: m);
      }
    }
    if (timeMatches.length >= 2) {
      final h = int.tryParse(timeMatches[1].group(1)!) ?? 0;
      final m = int.tryParse(timeMatches[1].group(2)!) ?? 0;
      if (h >= 0 && h < 24 && m >= 0 && m < 60) {
        close = TimeOfDay(hour: h, minute: m);
      }
    }

    const allDays = {1, 2, 3, 4, 5, 6, 7};
    if (mainText.trim().isEmpty ||
        mainText.toLowerCase().contains('ежедневно')) {
      return (
        days: Set<int>.from(allDays),
        open: open,
        close: close,
        breakStart: breakStart,
        breakEnd: breakEnd,
      );
    }

    final rangeMatch = RegExp(
      r'(Пн|Вт|Ср|Чт|Пт|Сб|Вс)\s*[–\-—]\s*(Пн|Вт|Ср|Чт|Пт|Сб|Вс)',
      caseSensitive: false,
    ).firstMatch(mainText);
    if (rangeMatch != null) {
      final start = shortWeekdaysRu.indexWhere(
            (d) => d.toLowerCase() == rangeMatch.group(1)!.toLowerCase(),
          ) +
          1;
      final end = shortWeekdaysRu.indexWhere(
            (d) => d.toLowerCase() == rangeMatch.group(2)!.toLowerCase(),
          ) +
          1;
      if (start >= 1 && end >= start) {
        return (
          days: {for (int d = start; d <= end; d++) d},
          open: open,
          close: close,
          breakStart: breakStart,
          breakEnd: breakEnd,
        );
      }
    }

    final foundDays = <int>{};
    final lower = mainText.toLowerCase();
    for (int i = 0; i < shortWeekdaysRu.length; i++) {
      final token = shortWeekdaysRu[i].toLowerCase();
      if (RegExp('(^|[^а-яё])$token([^а-яё]|\$)', caseSensitive: false)
          .hasMatch(lower)) {
        foundDays.add(i + 1);
      }
    }
    return (
      days: foundDays.isNotEmpty ? foundDays : Set<int>.from(allDays),
      open: open,
      close: close,
      breakStart: breakStart,
      breakEnd: breakEnd,
    );
  }
}
