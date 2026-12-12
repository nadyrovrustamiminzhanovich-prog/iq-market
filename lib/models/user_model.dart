import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:iqmarket/services/translation_service.dart';

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String photoUrl;
  final String accountType;
  final bool isVerified;
  final DateTime registrationDate;
  final DateTime lastActive;
  final bool hasRegistrationDate;
  final bool hasLastActive;
  final String verifiedPhone;
  final bool isTelegramVerified;
  final String telegramUsername;
  final bool postingRestricted;
  final int duplicateStrikeCount;
  final int reviewsCount;
  final double rating;
  final String location;
  final String status; // 'active' or 'banned'

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.photoUrl,
    required this.accountType,
    this.isVerified = false,
    required this.registrationDate,
    required this.lastActive,
    this.hasRegistrationDate = false,
    this.hasLastActive = false,
    this.verifiedPhone = '',
    this.isTelegramVerified = false,
    this.telegramUsername = '',
    this.postingRestricted = false,
    this.duplicateStrikeCount = 0,
    this.reviewsCount = 0,
    this.rating = 5.0,
    this.location = 'Чунджа',
    this.status = 'active',
  });

  DateTime get effectiveRegistrationDate =>
      hasRegistrationDate ? registrationDate : DateTime.fromMillisecondsSinceEpoch(0);

  DateTime get effectiveLastActive =>
      hasLastActive ? lastActive : DateTime.fromMillisecondsSinceEpoch(0);

  bool get isOnline {
    if (!hasLastActive) return false;
    final now = DateTime.now();
    if (lastActive.isAfter(now.add(const Duration(minutes: 2)))) return false;
    return now.difference(lastActive).inMinutes < 5;
  }

  String get displayContact {
    final candidate = verifiedPhone.isNotEmpty ? verifiedPhone : phone;
    if (candidate.isNotEmpty) {
      if (RegExp(r'^\d{10,15}$').hasMatch(candidate)) {
        return '+$candidate';
      }
      return candidate;
    }
    if (telegramUsername.isNotEmpty) {
      return telegramUsername.startsWith('@') ? telegramUsername : '@$telegramUsername';
    }
    if (email.isNotEmpty) return email;
    return '';
  }

  /// Разбирает дату из Firestore/Auth: [Timestamp], [DateTime], epoch (с/мс),
  /// сериализованный Map `{_seconds, _nanoseconds}`, ISO-8601 или RFC 2822 строку.
  static DateTime? parseFirestoreDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is num) {
      if (raw <= 0) return null;
      // Значения до 1e11 — секунды Unix, >= 1e11 — миллисекунды.
      final int ms = raw.abs() < 100000000000 ? (raw * 1000).round() : raw.toInt();
      return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
    }
    if (raw is Map) {
      final dynamic sec = raw['_seconds'] ?? raw['seconds'];
      if (sec is num) {
        final dynamic nsec = raw['_nanoseconds'] ?? raw['nanoseconds'] ?? 0;
        final int extraMs = nsec is num ? (nsec / 1000000).round() : 0;
        return DateTime.fromMillisecondsSinceEpoch(
          sec.toInt() * 1000 + extraMs,
          isUtc: true,
        ).toLocal();
      }
      return null;
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return null;
      final iso = DateTime.tryParse(trimmed);
      if (iso != null) return iso.isUtc ? iso.toLocal() : iso;
      return _parseRfc2822Date(trimmed);
    }
    return null;
  }

  /// Разбирает RFC 2822 дату (формат `userRecord.metadata.creationTime` в Firebase Auth).
  static DateTime? _parseRfc2822Date(String input) {
    const months = <String, int>{
      'jan': 1,
      'feb': 2,
      'mar': 3,
      'apr': 4,
      'may': 5,
      'jun': 6,
      'jul': 7,
      'aug': 8,
      'sep': 9,
      'oct': 10,
      'nov': 11,
      'dec': 12,
    };
    final match = RegExp(
      r'^(?:[A-Za-z]{3},\s*)?(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})(?:\s+(\d{2}):(\d{2})(?::(\d{2}))?)?(?:\s+(GMT|UTC|[+-]\d{4}))?$',
      caseSensitive: false,
    ).firstMatch(input);
    if (match == null) return null;

    final int? day = int.tryParse(match.group(1)!);
    final int? month = months[match.group(2)!.toLowerCase()];
    final int? year = int.tryParse(match.group(3)!);
    final int hour = int.tryParse(match.group(4) ?? '0') ?? 0;
    final int minute = int.tryParse(match.group(5) ?? '0') ?? 0;
    final int second = int.tryParse(match.group(6) ?? '0') ?? 0;
    if (day == null || month == null || year == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;

    final utc = DateTime.utc(year, month, day, hour, minute, second);
    final String? tz = match.group(7);
    if (tz != null && (tz.startsWith('+') || tz.startsWith('-'))) {
      final int sign = tz.startsWith('-') ? -1 : 1;
      final int tzHours = int.tryParse(tz.substring(1, 3)) ?? 0;
      final int tzMins = int.tryParse(tz.substring(3, 5)) ?? 0;
      return utc
          .subtract(Duration(hours: sign * tzHours, minutes: sign * tzMins))
          .toLocal();
    }
    return utc.toLocal();
  }

  /// Извлекает реальную дату регистрации из документа пользователя.
  /// Проверяет `registrationDate`, `createdAt`, `created_at`, `creationTime`
  /// и отбрасывает битые/нулевые даты до запуска проекта (< 2020 года).
  static DateTime? parseRegistrationDate(Map<String, dynamic>? map) {
    if (map == null) return null;
    const keys = ['registrationDate', 'createdAt', 'created_at', 'creationTime'];
    for (final key in keys) {
      final parsed = parseFirestoreDate(map[key]);
      if (parsed != null && parsed.toLocal().year >= 2020) {
        return parsed;
      }
    }
    return null;
  }

  static String formatDateDDMMYYYY(DateTime date) {
    final local = date.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    return '$d.$m.${local.year}';
  }

  /// Возвращает локализованную строку «На IQ-Market с DD.MM.YYYY года»,
  /// либо нейтральный статус продавца, если реальная дата неизвестна.
  static String formatMemberSince(DateTime? date, String lang) {
    if (date == null) {
      return TranslationService.t('iq_seller', lang);
    }
    final dateStr = formatDateDDMMYYYY(date);
    if (lang == 'Қазақша') {
      return '$dateStr жылдан бастап IQ-Market-те';
    } else if (lang == 'Уйғурчә') {
      return '$dateStr-жилдин башлап IQ-Market-тә';
    } else {
      return 'На IQ-Market с $dateStr года';
    }
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    final String rawName = map['name'] ?? map['displayName'] ?? map['userName'] ?? '';
    final String name = rawName.isNotEmpty ? rawName : 'Пользователь';

    final DateTime? rawReg = parseRegistrationDate(map);
    final DateTime? rawLast =
        parseFirestoreDate(map['lastActive']) ?? parseFirestoreDate(map['last_active']);

    final String vPhone = (map['verified_phone'] ?? '').toString();
    final String basePhone = (map['phone'] ?? map['phoneNumber'] ?? '').toString();

    return UserModel(
      uid: id,
      name: name,
      email: (map['email'] ?? '').toString(),
      phone: basePhone.isNotEmpty ? basePhone : vPhone,
      photoUrl: (map['photoUrl'] ?? map['photoURL'] ?? '').toString(),
      accountType: (map['accountType'] ?? 'Личный').toString(),
      isVerified: map['isVerified'] == true,
      registrationDate: rawReg ?? DateTime.now(),
      lastActive: rawLast ?? rawReg ?? DateTime.now(),
      hasRegistrationDate: rawReg != null,
      hasLastActive: rawLast != null,
      verifiedPhone: vPhone,
      isTelegramVerified: map['isTelegramVerified'] == true,
      telegramUsername: (map['telegram_username'] ?? '').toString(),
      postingRestricted: map['postingRestricted'] == true,
      duplicateStrikeCount: (map['duplicateStrikeCount'] as num?)?.toInt() ?? 0,
      reviewsCount: (map['reviewsCount'] as num?)?.toInt() ?? 0,
      rating: (map['rating'] as num?)?.toDouble() ?? 5.0,
      location: (map['location'] ?? 'Чунджа').toString(),
      status: (map['status'] ?? 'active').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'phone': phone,
      'photoUrl': photoUrl,
      'accountType': accountType,
      'isVerified': isVerified,
      'registrationDate': registrationDate,
      'lastActive': lastActive,
      'reviewsCount': reviewsCount,
      'rating': rating,
      'location': location,
      'status': status,
    };
  }
}
