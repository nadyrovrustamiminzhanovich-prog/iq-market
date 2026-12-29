import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/services/storage_service.dart';

/// Черновик одной позиции меню / услуги вместе с путями к локальным фото.
class DirectoryMenuDraftData {
  final DirectoryMenuItem item;
  final List<String> localPhotoPaths;

  const DirectoryMenuDraftData({
    required this.item,
    this.localPhotoPaths = const [],
  });

  Map<String, dynamic> toJson() {
    return {
      'item': item.toMap(),
      'localPhotoPaths': localPhotoPaths,
    };
  }

  factory DirectoryMenuDraftData.fromJson(Map<String, dynamic> map) {
    final rawItem = map['item'];
    final item = rawItem is Map
        ? DirectoryMenuItem.fromMap(Map<String, dynamic>.from(rawItem))
        : const DirectoryMenuItem(
            id: '',
            name: '',
            category: 'Горячее',
            price: 0,
          );
    final rawPaths = map['localPhotoPaths'];
    final paths = rawPaths is List
        ? rawPaths
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];
    return DirectoryMenuDraftData(
      item: item,
      localPhotoPaths: paths,
    );
  }
}

/// Полная модель черновика добавления организации в «Полезное рядом».
class DirectoryDraftData {
  final String sectionId;
  final String subCategory;
  final String city;
  final String title;
  final String phone;
  final List<String> extraPhones;
  final bool sameWhatsApp;
  final String whatsapp;
  final String address;
  final bool is24Hours;
  final String workingHours;
  final List<int> workDays;
  final int? openHour;
  final int? openMinute;
  final int? closeHour;
  final int? closeMinute;
  final bool hasBreak;
  final int? breakStartHour;
  final int? breakStartMinute;
  final int? breakEndHour;
  final int? breakEndMinute;
  final String deliveryType;
  final bool allowChat;
  final String twoGisUrl;
  final String instagramUrl;
  final String tiktokUrl;
  final String tags;
  final String description;
  final List<String> paymentMethods;
  final List<String> photoPaths;
  final List<DirectoryMenuDraftData> menuItems;
  final int activeTab;

  const DirectoryDraftData({
    this.sectionId = 'cafe',
    this.subCategory = '',
    this.city = 'Чунджа',
    this.title = '',
    this.phone = '',
    this.extraPhones = const [],
    this.sameWhatsApp = true,
    this.whatsapp = '',
    this.address = '',
    this.is24Hours = false,
    this.workingHours = '',
    this.workDays = const [1, 2, 3, 4, 5, 6, 7],
    this.openHour,
    this.openMinute,
    this.closeHour,
    this.closeMinute,
    this.hasBreak = false,
    this.breakStartHour,
    this.breakStartMinute,
    this.breakEndHour,
    this.breakEndMinute,
    this.deliveryType = 'none',
    this.allowChat = true,
    this.twoGisUrl = '',
    this.instagramUrl = '',
    this.tiktokUrl = '',
    this.tags = '',
    this.description = '',
    this.paymentMethods = const [],
    this.photoPaths = const [],
    this.menuItems = const [],
    this.activeTab = 0,
  });

  static bool _hasNonEmpty(String? v) => v != null && v.trim().isNotEmpty;

  /// Возвращает true только если пользователь реально ввёл данные или выбрал опции.
  /// Значения по умолчанию (раздел, город, все дни недели) черновиком не считаются.
  bool get hasMeaningfulContent =>
      _hasNonEmpty(title) ||
      _hasNonEmpty(phone) ||
      extraPhones.any((p) => p.trim().isNotEmpty) ||
      (!sameWhatsApp && _hasNonEmpty(whatsapp)) ||
      _hasNonEmpty(address) ||
      is24Hours ||
      openHour != null ||
      closeHour != null ||
      hasBreak ||
      breakStartHour != null ||
      breakEndHour != null ||
      _hasNonEmpty(workingHours) ||
      deliveryType != 'none' ||
      _hasNonEmpty(twoGisUrl) ||
      _hasNonEmpty(instagramUrl) ||
      _hasNonEmpty(tiktokUrl) ||
      _hasNonEmpty(tags) ||
      _hasNonEmpty(description) ||
      paymentMethods.isNotEmpty ||
      photoPaths.isNotEmpty ||
      menuItems.isNotEmpty;

  Map<String, dynamic> toJson() {
    return {
      'sectionId': sectionId,
      'subCategory': subCategory,
      'city': city,
      'title': title,
      'phone': phone,
      'extraPhones': extraPhones,
      'sameWhatsApp': sameWhatsApp,
      'whatsapp': whatsapp,
      'address': address,
      'is24Hours': is24Hours,
      'workingHours': workingHours,
      'workDays': workDays,
      'openHour': openHour,
      'openMinute': openMinute,
      'closeHour': closeHour,
      'closeMinute': closeMinute,
      'hasBreak': hasBreak,
      'breakStartHour': breakStartHour,
      'breakStartMinute': breakStartMinute,
      'breakEndHour': breakEndHour,
      'breakEndMinute': breakEndMinute,
      'deliveryType': deliveryType,
      'allowChat': allowChat,
      'twoGisUrl': twoGisUrl,
      'instagramUrl': instagramUrl,
      'tiktokUrl': tiktokUrl,
      'tags': tags,
      'description': description,
      'paymentMethods': paymentMethods,
      'photoPaths': photoPaths,
      'menuItems': menuItems.map((m) => m.toJson()).toList(),
      'activeTab': activeTab,
    };
  }

  static int? _optInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw is! List) return const <String>[];
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }

  factory DirectoryDraftData.fromJson(Map<String, dynamic> map) {
    final rawSection = map['sectionId']?.toString().trim() ?? '';
    final rawCity = map['city']?.toString().trim() ?? '';
    final rawDelivery = map['deliveryType']?.toString().trim() ?? '';
    final rawDays = map['workDays'];
    final parsedDays = rawDays is List
        ? rawDays
            .map(_optInt)
            .whereType<int>()
            .where((d) => d >= 1 && d <= 7)
            .toSet()
            .toList()
        : const <int>[1, 2, 3, 4, 5, 6, 7];
    final rawMenu = map['menuItems'];
    final parsedMenu = rawMenu is List
        ? rawMenu
            .whereType<Map>()
            .map((e) =>
                DirectoryMenuDraftData.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <DirectoryMenuDraftData>[];

    final parsedActiveTab = _optInt(map['activeTab']) ?? 0;

    return DirectoryDraftData(
      sectionId: rawSection.isNotEmpty ? rawSection : 'cafe',
      subCategory: map['subCategory']?.toString() ?? '',
      city: rawCity.isNotEmpty ? rawCity : 'Чунджа',
      title: map['title']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
      extraPhones: _parseStringList(map['extraPhones']),
      sameWhatsApp: map['sameWhatsApp'] != false,
      whatsapp: map['whatsapp']?.toString() ?? '',
      address: map['address']?.toString() ?? '',
      is24Hours: map['is24Hours'] == true,
      workingHours: map['workingHours']?.toString() ?? '',
      workDays:
          parsedDays.isNotEmpty ? parsedDays : const [1, 2, 3, 4, 5, 6, 7],
      openHour: _optInt(map['openHour']),
      openMinute: _optInt(map['openMinute']),
      closeHour: _optInt(map['closeHour']),
      closeMinute: _optInt(map['closeMinute']),
      hasBreak: map['hasBreak'] == true,
      breakStartHour: _optInt(map['breakStartHour']),
      breakStartMinute: _optInt(map['breakStartMinute']),
      breakEndHour: _optInt(map['breakEndHour']),
      breakEndMinute: _optInt(map['breakEndMinute']),
      deliveryType: (rawDelivery == 'free' || rawDelivery == 'courier')
          ? rawDelivery
          : 'none',
      allowChat: map['allowChat'] != false,
      twoGisUrl: map['twoGisUrl']?.toString() ?? '',
      instagramUrl: map['instagramUrl']?.toString() ?? '',
      tiktokUrl: map['tiktokUrl']?.toString() ?? '',
      tags: map['tags']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      paymentMethods: _parseStringList(map['paymentMethods']),
      photoPaths: _parseStringList(map['photoPaths']),
      menuItems: parsedMenu,
      activeTab: parsedActiveTab.clamp(0, 1),
    );
  }
}

/// Синхронное и отказоустойчивое хранилище черновика организации справочника.
class DirectoryDraftService {
  static const String draftKey = 'directory_draft';

  static DirectoryDraftData? decodeDraft(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final draft =
          DirectoryDraftData.fromJson(Map<String, dynamic>.from(decoded));
      return draft.hasMeaningfulContent ? draft : null;
    } catch (e) {
      debugPrint('[DirectoryDraftService] Corrupt draft JSON ignored: $e');
      return null;
    }
  }

  static String encodeDraft(DirectoryDraftData draft) =>
      jsonEncode(draft.toJson());

  /// Мгновенное синхронное чтение черновика без гонок и задержек.
  static DirectoryDraftData? loadSync() {
    try {
      final raw = StorageService.getString(draftKey);
      if (raw == null || raw.isEmpty) return null;
      final draft = decodeDraft(raw);
      if (draft == null) {
        clear();
      }
      return draft;
    } catch (e) {
      debugPrint('[DirectoryDraftService] loadSync error: $e');
      return null;
    }
  }

  static Future<void> save(DirectoryDraftData draft) async {
    try {
      if (!draft.hasMeaningfulContent) {
        await clear();
        return;
      }
      await StorageService.setString(draftKey, encodeDraft(draft));
    } catch (e) {
      debugPrint('[DirectoryDraftService] save error: $e');
    }
  }

  static Future<void> clear() async {
    try {
      await StorageService.remove(draftKey);
    } catch (e) {
      debugPrint('[DirectoryDraftService] clear error: $e');
    }
  }
}
