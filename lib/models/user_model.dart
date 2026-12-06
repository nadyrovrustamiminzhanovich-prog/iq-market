import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _parseFirestoreDate(dynamic raw) {
  if (raw == null) return null;
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
  if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
  return null;
}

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

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    final String rawName = map['name'] ?? map['displayName'] ?? map['userName'] ?? '';
    final String name = rawName.isNotEmpty ? rawName : 'Пользователь';

    final DateTime? rawReg = _parseFirestoreDate(map['registrationDate']) ??
        _parseFirestoreDate(map['createdAt']) ??
        _parseFirestoreDate(map['created_at']);
    final DateTime? rawLast =
        _parseFirestoreDate(map['lastActive']) ?? _parseFirestoreDate(map['last_active']);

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
