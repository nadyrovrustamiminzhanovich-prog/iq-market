import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:iqmarket/services/translation_service.dart';

enum DirectorySection {
  cafe,
  medicine,
  autoServices,
  masters,
  emergency,
  hotSprings,
  hotels,
  flowers,
}

class DirectorySubCategoryGroup {
  final String id;
  final String titleKey;
  final IconData icon;
  final List<String> subCategories;

  const DirectorySubCategoryGroup({
    required this.id,
    required this.titleKey,
    required this.icon,
    required this.subCategories,
  });
}

extension DirectorySectionX on DirectorySection {
  static const Set<String> legacyAutoSubCategories = {
    'СТО',
    'СТО и авто',
    'Автоэлектрик',
    'Автострахование',
    'Эвакуатор',
    'Автозапчасти',
    'Шиномонтаж',
    'Автомойка',
  };

  static const List<DirectorySubCategoryGroup> mastersGroups = [
    DirectorySubCategoryGroup(
      id: 'tech',
      titleKey: 'dir_masters_group_tech',
      icon: Icons.devices_other_rounded,
      subCategories: [
        'Бытовая техника',
        'Телефоны и ПК',
      ],
    ),
    DirectorySubCategoryGroup(
      id: 'home',
      titleKey: 'dir_masters_group_home',
      icon: Icons.home_repair_service_rounded,
      subCategories: [
        'Электрик',
        'Сантехник',
        'Сварщик',
        'Грузоперевозки / Спецтехника',
        'Другое',
      ],
    ),
  ];
  String get id {
    switch (this) {
      case DirectorySection.cafe:
        return 'cafe';
      case DirectorySection.medicine:
        return 'medicine';
      case DirectorySection.autoServices:
        return 'auto_services';
      case DirectorySection.masters:
        return 'masters';
      case DirectorySection.emergency:
        return 'emergency';
      case DirectorySection.hotSprings:
        return 'hot_springs';
      case DirectorySection.hotels:
        return 'hotels';
      case DirectorySection.flowers:
        return 'flowers';
    }
  }

  static DirectorySection fromId(String? value) {
    switch (value) {
      case 'medicine':
        return DirectorySection.medicine;
      case 'auto_services':
        return DirectorySection.autoServices;
      case 'masters':
        return DirectorySection.masters;
      case 'emergency':
        return DirectorySection.emergency;
      case 'hot_springs':
        return DirectorySection.hotSprings;
      case 'hotels':
        return DirectorySection.hotels;
      case 'flowers':
        return DirectorySection.flowers;
      case 'cafe':
      default:
        return DirectorySection.cafe;
    }
  }

  String homeTitle(String lang) {
    switch (this) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_cafe_title', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_med_title', lang);
      case DirectorySection.autoServices:
        return TranslationService.t('dir_auto_title', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_masters_title', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_emergency_title', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_hotsprings_title', lang);
      case DirectorySection.hotels:
        return TranslationService.t('dir_hotels_title', lang);
      case DirectorySection.flowers:
        return TranslationService.t('dir_flowers_title', lang);
    }
  }

  String flatTitle(String lang) {
    switch (this) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_cafe_title_flat', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_med_title', lang);
      case DirectorySection.autoServices:
        return TranslationService.t('dir_auto_title_flat', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_masters_title_flat', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_emergency_title_flat', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_hotsprings_title_flat', lang);
      case DirectorySection.hotels:
        return TranslationService.t('dir_hotels_title_flat', lang);
      case DirectorySection.flowers:
        return TranslationService.t('dir_flowers_title_flat', lang);
    }
  }

  String subtitle(String lang) {
    switch (this) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_cafe_sub', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_med_sub', lang);
      case DirectorySection.autoServices:
        return TranslationService.t('dir_auto_sub', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_masters_sub', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_emergency_sub', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_hotsprings_sub', lang);
      case DirectorySection.hotels:
        return TranslationService.t('dir_hotels_sub', lang);
      case DirectorySection.flowers:
        return TranslationService.t('dir_flowers_sub', lang);
    }
  }

  String get assetPath {
    switch (this) {
      case DirectorySection.cafe:
        return 'assets/images/directory/cafe_3d.png';
      case DirectorySection.medicine:
        return 'assets/images/directory/medicine_3d.png';
      case DirectorySection.autoServices:
        return 'assets/images/directory/auto_services_3d.png';
      case DirectorySection.masters:
        return 'assets/images/directory/masters_3d.png';
      case DirectorySection.emergency:
        return 'assets/images/directory/emergency_3d.png';
      case DirectorySection.hotSprings:
        return 'assets/images/directory/hotsprings_3d.png';
      case DirectorySection.hotels:
        return 'assets/images/directory/hotels_3d.png';
      case DirectorySection.flowers:
        return 'assets/images/directory/flowers_3d.png';
    }
  }

  IconData get fallbackIcon {
    switch (this) {
      case DirectorySection.cafe:
        return Icons.restaurant_rounded;
      case DirectorySection.medicine:
        return Icons.medical_services_rounded;
      case DirectorySection.autoServices:
        return Icons.directions_car_rounded;
      case DirectorySection.masters:
        return Icons.build_rounded;
      case DirectorySection.emergency:
        return Icons.phone_in_talk_rounded;
      case DirectorySection.hotSprings:
        return Icons.hot_tub_rounded;
      case DirectorySection.hotels:
        return Icons.hotel_rounded;
      case DirectorySection.flowers:
        return Icons.local_florist_rounded;
    }
  }

  List<Color> get gradientColors {
    switch (this) {
      case DirectorySection.cafe:
        return const [Color(0xFFFFF6EB), Color(0xFFFDEBD6)];
      case DirectorySection.medicine:
        return const [Color(0xFFEBF9F4), Color(0xFFD5F2E8)];
      case DirectorySection.autoServices:
        return const [Color(0xFFF1F1FC), Color(0xFFE3E2FA)];
      case DirectorySection.masters:
        return const [Color(0xFFEEF6FD), Color(0xFFDAEBFB)];
      case DirectorySection.emergency:
        return const [Color(0xFFFDF0F3), Color(0xFFFADCE3)];
      case DirectorySection.hotSprings:
        return const [Color(0xFFEBFAFB), Color(0xFFD3F2F5)];
      case DirectorySection.hotels:
        return const [Color(0xFFF3F0FF), Color(0xFFE4DEFC)];
      case DirectorySection.flowers:
        return const [Color(0xFFFFF0F6), Color(0xFFFCDCE9)];
    }
  }

  Color get borderColor {
    switch (this) {
      case DirectorySection.cafe:
        return const Color(0xFFF7D4AC);
      case DirectorySection.medicine:
        return const Color(0xFFA7E4CF);
      case DirectorySection.autoServices:
        return const Color(0xFFC5C4F2);
      case DirectorySection.masters:
        return const Color(0xFFB5D6F6);
      case DirectorySection.emergency:
        return const Color(0xFFF3BAC7);
      case DirectorySection.hotSprings:
        return const Color(0xFFA2E2E9);
      case DirectorySection.hotels:
        return const Color(0xFFC9BDF8);
      case DirectorySection.flowers:
        return const Color(0xFFF6B5D0);
    }
  }

  Color get accentColor {
    switch (this) {
      case DirectorySection.cafe:
        return const Color(0xFFF2A04B);
      case DirectorySection.medicine:
        return const Color(0xFF16A879);
      case DirectorySection.autoServices:
        return const Color(0xFF6866D9);
      case DirectorySection.masters:
        return const Color(0xFF3989DF);
      case DirectorySection.emergency:
        return const Color(0xFFE45F7C);
      case DirectorySection.hotSprings:
        return const Color(0xFF18A9B8);
      case DirectorySection.hotels:
        return const Color(0xFF7C5CE0);
      case DirectorySection.flowers:
        return const Color(0xFFEC4899);
    }
  }

  List<String> get subCategories {
    switch (this) {
      case DirectorySection.cafe:
        return const [
          'Все',
          'Кафе',
          'Столовая',
          'Фастфуд',
          'Домашняя еда / Полуфабрикаты',
          'Торты и выпечка',
          'Банкетный зал',
          'Мясная лавка / Халяль',
          'Другое',
        ];
      case DirectorySection.medicine:
        return const [
          'Все',
          'Аптека',
          'Частная клиника',
          'Лаборатория',
          'Стоматология',
          'Оптика',
          'Ветеринария',
          'Массаж',
          'Другое',
        ];
      case DirectorySection.autoServices:
        return const [
          'Все',
          'СТО',
          'Автозапчасти',
          'Автоэлектрик',
          'Автострахование',
          'Эвакуатор',
          'Другое',
        ];
      case DirectorySection.masters:
        return const [
          'Все',
          'Бытовая техника',
          'Телефоны и ПК',
          'Электрик',
          'Сантехник',
          'Сварщик',
          'Грузоперевозки / Спецтехника',
          'Другое',
        ];
      case DirectorySection.emergency:
        return const [
          'Все',
          'Больница / Регистратура',
          'Казпочта',
          'Акимат',
          'ЦОН',
          'Газ',
          'Водоканал',
          'ГЭС / Свет',
          'Интернет',
          'Ассенизатор / Откачка',
          'Стирка ковров',
          'Отопление и котлы',
          'Строительство и ремонт',
          'Другое',
        ];
      case DirectorySection.hotSprings:
        return const [
          'Все',
          'Горячие источники и базы отдыха',
          'Другое',
        ];
      case DirectorySection.hotels:
        return const [
          'Все',
          'Гостиница',
          'Отель',
          'Хостел',
          'Гостевой дом',
          'Посуточные номера',
          'Другое',
        ];
      case DirectorySection.flowers:
        return const [
          'Все',
          'Букеты',
          'Цветочный магазин',
          'Комнатные растения',
          'Шары и подарки',
          'Свадебная флористика',
          'Оформление праздников',
          'Другое',
        ];
    }
  }

  /// Понятные готовые варианты особенностей/услуг для быстрого выбора нажатием.
  List<String> get presetTags {
    switch (this) {
      case DirectorySection.cafe:
      case DirectorySection.medicine:
      case DirectorySection.autoServices:
      case DirectorySection.masters:
      case DirectorySection.emergency:
        return const [];
      case DirectorySection.hotSprings:
        return const [
          'Открытый бассейн',
          'Крытый бассейн',
          'Детский бассейн',
          'Кафе на территории',
          'Мангал и беседки',
          'Парковка',
          'Wi-Fi',
        ];
      case DirectorySection.hotels:
        return const [
          'Wi-Fi',
          'Парковка',
          'Кондиционер',
          'Завтрак',
          'Круглосуточный ресепшен',
          'Душ в номере',
          'ТВ',
        ];
      case DirectorySection.flowers:
        return const [
          'Доставка за 1 час',
          'Открытка в подарок',
          'Фото букета до отправки',
          'Круглосуточно',
          'Оформление подарков',
          'Воздушные шары',
          'Свежая поставка',
        ];
    }
  }
}

class DirectoryMenuItem {
  final String id;
  final String name;
  final String category;
  final int price;
  final String description;
  final String photoUrl;
  final List<String> photoUrls;
  final String phone;

  const DirectoryMenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    this.description = '',
    this.photoUrl = '',
    this.photoUrls = const [],
    this.phone = '',
  });

  List<String> get allPhotos {
    final result = <String>[];
    final seen = <String>{};
    final primary = photoUrl.trim();
    if (primary.isNotEmpty && seen.add(primary)) {
      result.add(primary);
    }
    for (final raw in photoUrls) {
      final cleaned = raw.trim();
      if (cleaned.isNotEmpty && seen.add(cleaned)) {
        result.add(cleaned);
      }
    }
    return result;
  }

  DirectoryMenuItem copyWith({
    String? id,
    String? name,
    String? category,
    int? price,
    String? description,
    String? photoUrl,
    List<String>? photoUrls,
    String? phone,
  }) {
    return DirectoryMenuItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      price: price ?? this.price,
      description: description ?? this.description,
      photoUrl: photoUrl ?? this.photoUrl,
      photoUrls: photoUrls ?? this.photoUrls,
      phone: phone ?? this.phone,
    );
  }

  Map<String, dynamic> toMap() {
    final photos = allPhotos;
    return {
      'id': id,
      'name': name,
      'category': category,
      'price': price,
      'description': description,
      'photoUrl': photos.isNotEmpty ? photos.first : '',
      'photoUrls': photos,
      if (phone.isNotEmpty) 'phone': phone,
    };
  }

  factory DirectoryMenuItem.fromMap(Map<String, dynamic> map) {
    final rawPrice = map['price'];
    final int parsedPrice = rawPrice is num
        ? rawPrice.toInt()
        : int.tryParse(rawPrice?.toString() ?? '') ?? 0;
    final merged = <String>[];
    final seen = <String>{};
    final legacyUrl = map['photoUrl']?.toString().trim() ?? '';
    if (legacyUrl.isNotEmpty && seen.add(legacyUrl)) {
      merged.add(legacyUrl);
    }
    final rawList = map['photoUrls'];
    if (rawList is List) {
      for (final entry in rawList) {
        final cleaned = entry?.toString().trim() ?? '';
        if (cleaned.isNotEmpty && seen.add(cleaned)) {
          merged.add(cleaned);
        }
      }
    }
    return DirectoryMenuItem(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      category: map['category']?.toString() ?? 'Горячее',
      price: parsedPrice,
      description: map['description']?.toString() ?? '',
      photoUrl: merged.isNotEmpty ? merged.first : '',
      photoUrls: merged,
      phone: map['phone']?.toString().trim() ?? '',
    );
  }
}

class DirectoryItemModel {
  static const List<String> standardPaymentMethods = [
    'Наличные',
    'Kaspi QR',
    'Freedom Bank',
    'Народный банк',
    'Банковская карта',
  ];

  /// Глобальный флаг встроенного чата в «Полезное рядом».
  /// Временно выключен (основные каналы — звонок и WhatsApp);
  /// чтобы вернуть чат везде, переключите в `true`.
  static const bool directoryChatEnabled = false;

  final String id;
  final DirectorySection section;
  final String subCategory;
  final String title;
  final String description;
  final String city;
  final String address;
  final String phone;
  final List<String> extraPhones;
  final String whatsapp;

  List<String> get allPhones {
    final result = <String>[];
    void addUnique(String raw) {
      final t = raw.trim();
      if (t.isNotEmpty && !result.contains(t)) result.add(t);
    }

    addUnique(phone);
    for (final p in extraPhones) {
      addUnique(p);
    }
    return result;
  }
  final String workingHours;
  final bool is24Hours;
  final String deliveryType; // 'none' | 'courier' | 'free'
  final bool allowChat;

  bool get hasDelivery =>
      (section == DirectorySection.cafe ||
          section == DirectorySection.flowers) &&
      (deliveryType == 'free' || deliveryType == 'courier');

  static String _normalizeDeliveryType(String? raw) =>
      (raw == 'free' || raw == 'courier') ? raw! : 'none';
  final String twoGisUrl;
  final String instagramUrl;
  final String tiktokUrl;
  final List<String> photos;
  final List<String> tags;
  final List<String> paymentMethods;
  final List<DirectoryMenuItem> menuItems;
  final String status; // pending | approved | rejected
  final String rejectionReason;
  final String authorId;
  final String authorName;
  final bool isVerified;
  final double ratingAvg;
  final int reviewsCount;
  final int ratingSum;
  final int views;
  final DateTime createdAt;
  final DateTime updatedAt;

  const DirectoryItemModel({
    required this.id,
    required this.section,
    required this.subCategory,
    required this.title,
    this.description = '',
    required this.city,
    this.address = '',
    this.phone = '',
    this.extraPhones = const [],
    this.whatsapp = '',
    this.workingHours = '',
    this.is24Hours = false,
    this.deliveryType = 'none',
    this.allowChat = true,
    this.twoGisUrl = '',
    this.instagramUrl = '',
    this.tiktokUrl = '',
    this.photos = const [],
    this.tags = const [],
    this.paymentMethods = const [],
    this.menuItems = const [],
    this.status = 'pending',
    this.rejectionReason = '',
    required this.authorId,
    this.authorName = '',
    this.isVerified = false,
    this.ratingAvg = 0.0,
    this.reviewsCount = 0,
    this.ratingSum = 0,
    this.views = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  DirectoryItemModel copyWith({
    String? id,
    DirectorySection? section,
    String? subCategory,
    String? title,
    String? description,
    String? city,
    String? address,
    String? phone,
    List<String>? extraPhones,
    String? whatsapp,
    String? workingHours,
    bool? is24Hours,
    String? deliveryType,
    bool? allowChat,
    String? twoGisUrl,
    String? instagramUrl,
    String? tiktokUrl,
    List<String>? photos,
    List<String>? tags,
    List<String>? paymentMethods,
    List<DirectoryMenuItem>? menuItems,
    String? status,
    String? rejectionReason,
    String? authorId,
    String? authorName,
    bool? isVerified,
    double? ratingAvg,
    int? reviewsCount,
    int? ratingSum,
    int? views,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DirectoryItemModel(
      id: id ?? this.id,
      section: section ?? this.section,
      subCategory: subCategory ?? this.subCategory,
      title: title ?? this.title,
      description: description ?? this.description,
      city: city ?? this.city,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      extraPhones: extraPhones ?? this.extraPhones,
      whatsapp: whatsapp ?? this.whatsapp,
      workingHours: workingHours ?? this.workingHours,
      is24Hours: is24Hours ?? this.is24Hours,
      deliveryType: deliveryType ?? this.deliveryType,
      allowChat: allowChat ?? this.allowChat,
      twoGisUrl: twoGisUrl ?? this.twoGisUrl,
      instagramUrl: instagramUrl ?? this.instagramUrl,
      tiktokUrl: tiktokUrl ?? this.tiktokUrl,
      photos: photos ?? this.photos,
      tags: tags ?? this.tags,
      paymentMethods: paymentMethods ?? this.paymentMethods,
      menuItems: menuItems ?? this.menuItems,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      isVerified: isVerified ?? this.isVerified,
      ratingAvg: ratingAvg ?? this.ratingAvg,
      reviewsCount: reviewsCount ?? this.reviewsCount,
      ratingSum: ratingSum ?? this.ratingSum,
      views: views ?? this.views,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toFirestoreMap({bool useServerTimestamps = false}) {
    return {
      'section': section.id,
      'subCategory': subCategory,
      'title': title,
      'description': description,
      'city': city,
      'address': address,
      'phone': phone,
      'extraPhones': extraPhones,
      'whatsapp': whatsapp,
      'workingHours': workingHours,
      'is24Hours': is24Hours,
      'deliveryType': deliveryType,
      'allowChat': allowChat,
      'twoGisUrl': twoGisUrl,
      'instagramUrl': instagramUrl,
      'tiktokUrl': tiktokUrl,
      'photos': photos,
      'tags': tags,
      'paymentMethods': paymentMethods,
      'menuItems': menuItems.map((m) => m.toMap()).toList(),
      'status': status,
      'rejectionReason': rejectionReason,
      'authorId': authorId,
      'authorName': authorName,
      'isVerified': isVerified,
      'ratingAvg': ratingAvg,
      'reviewsCount': reviewsCount,
      'ratingSum': ratingSum,
      'views': views,
      'createdAt': useServerTimestamps
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt),
      'updatedAt': useServerTimestamps
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt),
    };
  }

  Map<String, dynamic> toJsonMap() {
    return {
      'id': id,
      'section': section.id,
      'subCategory': subCategory,
      'title': title,
      'description': description,
      'city': city,
      'address': address,
      'phone': phone,
      'extraPhones': extraPhones,
      'whatsapp': whatsapp,
      'workingHours': workingHours,
      'is24Hours': is24Hours,
      'deliveryType': deliveryType,
      'allowChat': allowChat,
      'twoGisUrl': twoGisUrl,
      'instagramUrl': instagramUrl,
      'tiktokUrl': tiktokUrl,
      'photos': photos,
      'tags': tags,
      'paymentMethods': paymentMethods,
      'menuItems': menuItems.map((m) => m.toMap()).toList(),
      'status': status,
      'rejectionReason': rejectionReason,
      'authorId': authorId,
      'authorName': authorName,
      'isVerified': isVerified,
      'ratingAvg': ratingAvg,
      'reviewsCount': reviewsCount,
      'ratingSum': ratingSum,
      'views': views,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static DateTime _parseDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    return DateTime.now();
  }

  factory DirectoryItemModel.fromMap(Map<String, dynamic> map, String id) {
    final rawMenu = map['menuItems'];
    final List<DirectoryMenuItem> parsedMenu = rawMenu is List
        ? rawMenu
            .whereType<Map>()
            .map((m) => DirectoryMenuItem.fromMap(Map<String, dynamic>.from(m)))
            .toList()
        : const [];

    final rawSub = map['subCategory']?.toString() ?? '';
    var parsedSection = DirectorySectionX.fromId(map['section']?.toString());
    if (parsedSection == DirectorySection.masters &&
        DirectorySectionX.legacyAutoSubCategories.contains(rawSub)) {
      parsedSection = DirectorySection.autoServices;
    }

    return DirectoryItemModel(
      id: id,
      section: parsedSection,
      subCategory: rawSub,
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      city: map['city']?.toString() ?? 'Чунджа',
      address: map['address']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
      extraPhones: (map['extraPhones'] is List)
          ? (map['extraPhones'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .take(4)
              .toList()
          : const [],
      whatsapp: map['whatsapp']?.toString() ?? '',
      workingHours: map['workingHours']?.toString() ?? '',
      is24Hours: map['is24Hours'] == true,
      deliveryType: _normalizeDeliveryType(map['deliveryType']?.toString()),
      allowChat: map['allowChat'] != false,
      twoGisUrl: map['twoGisUrl']?.toString() ?? '',
      instagramUrl: map['instagramUrl']?.toString() ?? '',
      tiktokUrl: map['tiktokUrl']?.toString() ?? '',
      photos: (map['photos'] is List)
          ? (map['photos'] as List).map((e) => e.toString()).toList()
          : const [],
      tags: (map['tags'] is List)
          ? (map['tags'] as List).map((e) => e.toString()).toList()
          : const [],
      paymentMethods: (map['paymentMethods'] is List)
          ? (map['paymentMethods'] as List).map((e) => e.toString()).toList()
          : const [],
      menuItems: parsedMenu,
      status: map['status']?.toString() ?? 'pending',
      rejectionReason: map['rejectionReason']?.toString() ?? '',
      authorId: map['authorId']?.toString() ?? '',
      authorName: map['authorName']?.toString() ?? '',
      isVerified: map['isVerified'] == true,
      ratingAvg: (map['ratingAvg'] is num)
          ? (map['ratingAvg'] as num).toDouble()
          : 0.0,
      reviewsCount: (map['reviewsCount'] is num)
          ? (map['reviewsCount'] as num).toInt()
          : 0,
      ratingSum: (map['ratingSum'] is num)
          ? (map['ratingSum'] as num).toInt()
          : 0,
      views: (map['views'] is num) ? (map['views'] as num).toInt() : 0,
      createdAt: _parseDate(map['createdAt']),
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  factory DirectoryItemModel.fromJsonMap(Map<String, dynamic> map) {
    return DirectoryItemModel.fromMap(map, map['id']?.toString() ?? '');
  }
}

class DirectoryReviewModel {
  final String id;
  final String itemId;
  final String userId;
  final String userName;
  final int rating;
  final String comment;
  final List<String> photos;
  final String ownerReply;
  final DateTime? ownerReplyAt;
  final String ownerReplyAuthorName;
  final DateTime createdAt;

  const DirectoryReviewModel({
    required this.id,
    required this.itemId,
    required this.userId,
    required this.userName,
    required this.rating,
    required this.comment,
    this.photos = const [],
    this.ownerReply = '',
    this.ownerReplyAt,
    this.ownerReplyAuthorName = '',
    required this.createdAt,
  });

  DirectoryReviewModel copyWith({
    String? id,
    String? itemId,
    String? userId,
    String? userName,
    int? rating,
    String? comment,
    List<String>? photos,
    String? ownerReply,
    DateTime? ownerReplyAt,
    String? ownerReplyAuthorName,
    DateTime? createdAt,
  }) {
    return DirectoryReviewModel(
      id: id ?? this.id,
      itemId: itemId ?? this.itemId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      photos: photos ?? this.photos,
      ownerReply: ownerReply ?? this.ownerReply,
      ownerReplyAt: ownerReplyAt ?? this.ownerReplyAt,
      ownerReplyAuthorName: ownerReplyAuthorName ?? this.ownerReplyAuthorName,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap({bool useServerTimestamp = false}) => {
        'itemId': itemId,
        'userId': userId,
        'userName': userName,
        'rating': rating,
        'comment': comment,
        'photos': photos.take(3).toList(),
        if (ownerReply.isNotEmpty) 'ownerReply': ownerReply,
        if (ownerReplyAt != null)
          'ownerReplyAt': Timestamp.fromDate(ownerReplyAt!),
        if (ownerReplyAuthorName.isNotEmpty)
          'ownerReplyAuthorName': ownerReplyAuthorName,
        'createdAt': useServerTimestamp
            ? FieldValue.serverTimestamp()
            : Timestamp.fromDate(createdAt),
      };

  factory DirectoryReviewModel.fromMap(Map<String, dynamic> map, String id) {
    final rawDate = map['createdAt'];
    final DateTime parsedDate = rawDate is Timestamp
        ? rawDate.toDate()
        : (rawDate is String ? DateTime.tryParse(rawDate) : null) ??
            DateTime.now();

    final rawReplyDate = map['ownerReplyAt'];
    final DateTime? parsedReplyDate = rawReplyDate is Timestamp
        ? rawReplyDate.toDate()
        : (rawReplyDate is String ? DateTime.tryParse(rawReplyDate) : null);

    final rawPhotos = map['photos'];
    final List<String> parsedPhotos = rawPhotos is List
        ? rawPhotos
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .take(3)
            .toList()
        : const [];

    return DirectoryReviewModel(
      id: id,
      itemId: map['itemId']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      userName: map['userName']?.toString() ?? 'Пользователь',
      rating: (map['rating'] is num) ? (map['rating'] as num).toInt() : 5,
      comment: map['comment']?.toString() ?? '',
      photos: parsedPhotos,
      ownerReply: map['ownerReply']?.toString() ?? '',
      ownerReplyAt: parsedReplyDate,
      ownerReplyAuthorName: map['ownerReplyAuthorName']?.toString() ?? '',
      createdAt: parsedDate,
    );
  }
}

/// Стандартные экстренные номера РК (используются только как фолбэк,
/// если админ ещё не добавил локальные номера Чунджи в Firestore).
class DirectoryDefaultData {
  static List<DirectoryItemModel> get baseEmergencyItems => const [];
}
