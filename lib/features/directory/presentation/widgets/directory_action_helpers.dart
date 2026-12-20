import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';

class DirectoryActionHelpers {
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
        _copyFallback(context, phone, 'Не удалось открыть звонилку. Номер скопирован: $phone');
      }
    } catch (_) {
      if (context.mounted) {
        _copyFallback(context, phone, 'Номер скопирован: $phone');
      }
    }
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
        _copyFallback(context, rawPhone, 'Не удалось открыть WhatsApp. Номер скопирован.');
      }
    } catch (_) {
      if (context.mounted) {
        _copyFallback(context, rawPhone, 'Номер скопирован: $rawPhone');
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
        _copyFallback(context, extracted ?? query, 'Не удалось открыть 2GIS. Скопировано.');
      }
    } catch (_) {
      if (context.mounted) {
        _copyFallback(context, extracted ?? query, 'Скопировано: ${extracted ?? query}');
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
        _copyFallback(context, rawUrl, 'Ссылка скопирована');
      }
      return;
    }
    try {
      final ok = await launchUrl(
        Uri.parse(extracted),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && context.mounted) {
        _copyFallback(context, extracted, 'Ссылка скопирована: $extracted');
      }
    } catch (_) {
      if (context.mounted) {
        _copyFallback(context, extracted, 'Ссылка скопирована: $extracted');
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
