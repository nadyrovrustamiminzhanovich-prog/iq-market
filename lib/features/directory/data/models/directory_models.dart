import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:iqmarket/services/translation_service.dart';

enum DirectorySection {
  cafe,
  medicine,
  masters,
  emergency,
  hotSprings,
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
  static const List<DirectorySubCategoryGroup> mastersGroups = [
    DirectorySubCategoryGroup(
      id: 'auto',
      titleKey: 'dir_masters_group_auto',
      icon: Icons.directions_car_rounded,
      subCategories: [
        'СТО и авто',
        'Автоэлектрик',
        'Автострахование',
        'Эвакуатор',
        'Автозапчасти',
      ],
    ),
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
      case DirectorySection.masters:
        return 'masters';
      case DirectorySection.emergency:
        return 'emergency';
      case DirectorySection.hotSprings:
        return 'hot_springs';
    }
  }

  static DirectorySection fromId(String? value) {
    switch (value) {
      case 'medicine':
        return DirectorySection.medicine;
      case 'masters':
        return DirectorySection.masters;
      case 'emergency':
        return DirectorySection.emergency;
      case 'hot_springs':
        return DirectorySection.hotSprings;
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
      case DirectorySection.masters:
        return TranslationService.t('dir_masters_title', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_emergency_title', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_hotsprings_title', lang);
    }
  }

  String flatTitle(String lang) {
    switch (this) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_cafe_title_flat', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_med_title', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_masters_title_flat', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_emergency_title_flat', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_hotsprings_title_flat', lang);
    }
  }

  String subtitle(String lang) {
    switch (this) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_cafe_sub', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_med_sub', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_masters_sub', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_emergency_sub', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_hotsprings_sub', lang);
    }
  }

  String get assetPath {
    switch (this) {
      case DirectorySection.cafe:
        return 'assets/images/directory/cafe_3d.png';
      case DirectorySection.medicine:
        return 'assets/images/directory/medicine_3d.png';
      case DirectorySection.masters:
        return 'assets/images/directory/masters_3d.png';
      case DirectorySection.emergency:
        return 'assets/images/directory/emergency_3d.png';
      case DirectorySection.hotSprings:
        return 'assets/images/directory/hot_springs_3d.png';
    }
  }

  IconData get fallbackIcon {
    switch (this) {
      case DirectorySection.cafe:
        return Icons.restaurant_rounded;
      case DirectorySection.medicine:
        return Icons.medical_services_rounded;
      case DirectorySection.masters:
        return Icons.build_rounded;
      case DirectorySection.emergency:
        return Icons.phone_in_talk_rounded;
      case DirectorySection.hotSprings:
        return Icons.hot_tub_rounded;
    }
  }

  List<Color> get gradientColors {
    switch (this) {
      case DirectorySection.cafe:
        return const [Color(0xFFFFF6E5), Color(0xFFFFDFB0)];
      case DirectorySection.medicine:
        return const [Color(0xFFEBFAF3), Color(0xFFBDF2DA)];
      case DirectorySection.masters:
        return const [Color(0xFFEDF5FF), Color(0xFFC6DFFF)];
      case DirectorySection.emergency:
        return const [Color(0xFFFFF0F2), Color(0xFFFFC9D2)];
      case DirectorySection.hotSprings:
        return const [Color(0xFFE0F7FA), Color(0xFFB2EBF2)];
    }
  }

  Color get borderColor {
    switch (this) {
      case DirectorySection.cafe:
        return const Color(0xFFFAD7A0);
      case DirectorySection.medicine:
        return const Color(0xFF9CE8C8);
      case DirectorySection.masters:
        return const Color(0xFFAED1FE);
      case DirectorySection.emergency:
        return const Color(0xFFFBB1BE);
      case DirectorySection.hotSprings:
        return const Color(0xFF80DEEA);
    }
  }

  Color get accentColor {
    switch (this) {
      case DirectorySection.cafe:
        return const Color(0xFFEA580C);
      case DirectorySection.medicine:
        return const Color(0xFF059669);
      case DirectorySection.masters:
        return const Color(0xFF2563EB);
      case DirectorySection.emergency:
        return const Color(0xFFE11D48);
      case DirectorySection.hotSprings:
        return const Color(0xFF0891B2);
    }
  }

  List<String> get subCategories {
    switch (this) {
      case DirectorySection.cafe:
        return const [
          'Все',
          'Кафе',
          'Столовая',
          'Самса и тандыр',
          'Суши и пицца',
          'Донер и фастфуд',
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
          'Медсестра / Капельницы',
          'Оптика',
          'Ветеринар',
          'Массаж',
          'Другое',
        ];
      case DirectorySection.masters:
        return const [
          'Все',
          'СТО и авто',
          'Автоэлектрик',
          'Автострахование',
          'Эвакуатор',
          'Автозапчасти',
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
          'Отопление и котлы',
          'Ассенизатор / Откачка',
          'Окна, двери, потолки',
          'Строительство и ремонт',
          'Стирка ковров',
          'Интернет',
          'Нотариус / Юрист',
          'ГЭС / Свет',
          'Водоканал',
          'Газ',
          'Экстренные',
          'Пожарная',
          'Акимат и ЦОН',
          'Казпочта',
          'Больница / Регистратура',
          'Другое',
        ];
      case DirectorySection.hotSprings:
        return const [
          'Все',
          'Горячие источники и базы отдыха',
          'Другое',
        ];
    }
  }

  /// Понятные готовые варианты особенностей/услуг для быстрого выбора нажатием.
  List<String> get presetTags {
    switch (this) {
      case DirectorySection.cafe:
        return const [
          'Халяль',
          'Кабинки',
          'Летняя терраса',
          'На вынос',
          'Круглосуточно',
          'Детская зона',
          'Wi-Fi',
          'Живая музыка',
        ];
      case DirectorySection.medicine:
        return const [
          'Круглосуточно 24/7',
          'УЗИ',
          'Анализы',
          'Приём детей',
          'Выезд на дом',
          'Процедурный кабинет',
          'Без очереди',
          'По записи',
          'Льготные лекарства',
        ];
      case DirectorySection.masters:
        return const [
          'Выезд на дом',
          'Гарантия',
          'Срочный выезд',
          'Бесплатная диагностика',
          'Свои запчасти',
          'Без выходных',
          'Опыт 5+ лет',
        ];
      case DirectorySection.emergency:
        return const [];
      case DirectorySection.hotSprings:
        return const [
          'Открытый бассейн',
          'Крытый бассейн',
          'Детский бассейн',
          'Коттеджи',
          'Кафе на территории',
          'Мангал и беседки',
          'Баня / Сауна',
          'Парковка',
          'Wi-Fi',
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

  const DirectoryMenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    this.description = '',
    this.photoUrl = '',
  });

  DirectoryMenuItem copyWith({
    String? id,
    String? name,
    String? category,
    int? price,
    String? description,
    String? photoUrl,
  }) {
    return DirectoryMenuItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      price: price ?? this.price,
      description: description ?? this.description,
      photoUrl: photoUrl ?? this.photoUrl,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'price': price,
        'description': description,
        'photoUrl': photoUrl,
      };

  factory DirectoryMenuItem.fromMap(Map<String, dynamic> map) {
    final rawPrice = map['price'];
    final int parsedPrice = rawPrice is num
        ? rawPrice.toInt()
        : int.tryParse(rawPrice?.toString() ?? '') ?? 0;
    return DirectoryMenuItem(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      category: map['category']?.toString() ?? 'Горячее',
      price: parsedPrice,
      description: map['description']?.toString() ?? '',
      photoUrl: map['photoUrl']?.toString() ?? '',
    );
  }
}

class DirectoryItemModel {
  static const List<String> standardPaymentMethods = [
    'Наличные',
    'Kaspi QR',
    'Перевод на карту',
    'Банковская карта',
  ];

  final String id;
  final DirectorySection section;
  final String subCategory;
  final String title;
  final String description;
  final String city;
  final String address;
  final String phone;
  final String whatsapp;
  final String workingHours;
  final bool is24Hours;
  final String deliveryType; // 'none' | 'courier' | 'free'
  final bool allowChat;

  bool get hasDelivery => deliveryType == 'free' || deliveryType == 'courier';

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

    return DirectoryItemModel(
      id: id,
      section: DirectorySectionX.fromId(map['section']?.toString()),
      subCategory: map['subCategory']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      city: map['city']?.toString() ?? 'Чунджа',
      address: map['address']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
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
  final DateTime createdAt;

  const DirectoryReviewModel({
    required this.id,
    required this.itemId,
    required this.userId,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  Map<String, dynamic> toMap({bool useServerTimestamp = false}) => {
        'itemId': itemId,
        'userId': userId,
        'userName': userName,
        'rating': rating,
        'comment': comment,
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
    return DirectoryReviewModel(
      id: id,
      itemId: map['itemId']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      userName: map['userName']?.toString() ?? 'Пользователь',
      rating: (map['rating'] is num) ? (map['rating'] as num).toInt() : 5,
      comment: map['comment']?.toString() ?? '',
      createdAt: parsedDate,
    );
  }
}

/// Стандартные экстренные номера РК (используются только как фолбэк,
/// если админ ещё не добавил локальные номера Чунджи в Firestore).
class DirectoryDefaultData {
  static List<DirectoryItemModel> get baseEmergencyItems {
    final now = DateTime(2026, 1, 1);
    return [
      DirectoryItemModel(
        id: 'default_103',
        section: DirectorySection.emergency,
        subCategory: 'Экстренные',
        title: 'Скорая помощь — 103',
        description: 'Круглосуточная экстренная медицинская помощь',
        city: 'Все',
        phone: '103',
        workingHours: '24/7',
        is24Hours: true,
        status: 'approved',
        authorId: 'system',
        isVerified: true,
        createdAt: now,
        updatedAt: now,
      ),
      DirectoryItemModel(
        id: 'default_101',
        section: DirectorySection.emergency,
        subCategory: 'Пожарная',
        title: 'Пожарная служба — 101',
        description: 'Противопожарная служба и ЧС',
        city: 'Все',
        phone: '101',
        workingHours: '24/7',
        is24Hours: true,
        status: 'approved',
        authorId: 'system',
        isVerified: true,
        createdAt: now,
        updatedAt: now,
      ),
      DirectoryItemModel(
        id: 'default_102',
        section: DirectorySection.emergency,
        subCategory: 'Экстренные',
        title: 'Полиция — 102',
        description: 'Дежурная часть полиции',
        city: 'Все',
        phone: '102',
        workingHours: '24/7',
        is24Hours: true,
        status: 'approved',
        authorId: 'system',
        isVerified: true,
        createdAt: now,
        updatedAt: now,
      ),
      DirectoryItemModel(
        id: 'default_104',
        section: DirectorySection.emergency,
        subCategory: 'Газ',
        title: 'Аварийная газовая служба — 104',
        description: 'При запахе газа и аварийных ситуациях',
        city: 'Все',
        phone: '104',
        workingHours: '24/7',
        is24Hours: true,
        status: 'approved',
        authorId: 'system',
        isVerified: true,
        createdAt: now,
        updatedAt: now,
      ),
      DirectoryItemModel(
        id: 'default_112',
        section: DirectorySection.emergency,
        subCategory: 'Экстренные',
        title: 'Единый номер спасения — 112',
        description: 'Служба экстренного реагирования (бесплатно)',
        city: 'Все',
        phone: '112',
        workingHours: '24/7',
        is24Hours: true,
        status: 'approved',
        authorId: 'system',
        isVerified: true,
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}
