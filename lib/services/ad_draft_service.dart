import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:iqmarket/services/storage_service.dart';

/// Полная модель черновика объявления с обратной совместимостью со старыми ключами.
class AdDraftData {
  final String title;
  final String description;
  final String price;
  final bool isNegotiablePrice;
  final String phone;
  final String category;
  final String? subCategory;
  final bool isCategoryUserOverridden;
  final String location;
  final String? condition;
  final bool bargainAvailable;
  final bool canExchange;
  final bool hasDelivery;
  final List<String> imagePaths;
  final String? videoPath;

  // Характеристики по категориям
  final String? carBrand;
  final String? carModel;
  final String? carYear;
  final String? carBody;
  final String? carTransmission;
  final String? carDrive;
  final String? carFuel;
  final String? carColor;
  final String carMileage;
  final String carEngine;
  final String? reRooms;
  final String? reFloor;
  final String reArea;
  final String malWeight;
  final String malBreed;

  const AdDraftData({
    this.title = '',
    this.description = '',
    this.price = '',
    this.isNegotiablePrice = false,
    this.phone = '',
    this.category = 'all',
    this.subCategory,
    this.isCategoryUserOverridden = false,
    this.location = 'Чунджа',
    this.condition,
    this.bargainAvailable = false,
    this.canExchange = false,
    this.hasDelivery = false,
    this.imagePaths = const [],
    this.videoPath,
    this.carBrand,
    this.carModel,
    this.carYear,
    this.carBody,
    this.carTransmission,
    this.carDrive,
    this.carFuel,
    this.carColor,
    this.carMileage = '',
    this.carEngine = '',
    this.reRooms,
    this.reFloor,
    this.reArea = '',
    this.malWeight = '',
    this.malBreed = '',
  });

  static bool _hasNonEmpty(String? v) => v != null && v.trim().isNotEmpty;

  /// Возвращает true только если пользователь реально что-то ввёл или выбрал.
  /// Автоподставленный телефон и дефолтный город "Чунджа" черновиком не считаются.
  bool get hasMeaningfulContent =>
      _hasNonEmpty(title) ||
      _hasNonEmpty(description) ||
      _hasNonEmpty(price) ||
      isNegotiablePrice ||
      (category.isNotEmpty && category != 'all') ||
      _hasNonEmpty(subCategory) ||
      imagePaths.isNotEmpty ||
      _hasNonEmpty(videoPath) ||
      bargainAvailable ||
      canExchange ||
      hasDelivery ||
      _hasNonEmpty(condition) ||
      _hasNonEmpty(carBrand) ||
      _hasNonEmpty(carModel) ||
      _hasNonEmpty(carYear) ||
      _hasNonEmpty(carBody) ||
      _hasNonEmpty(carTransmission) ||
      _hasNonEmpty(carDrive) ||
      _hasNonEmpty(carFuel) ||
      _hasNonEmpty(carColor) ||
      _hasNonEmpty(carMileage) ||
      _hasNonEmpty(carEngine) ||
      _hasNonEmpty(reRooms) ||
      _hasNonEmpty(reFloor) ||
      _hasNonEmpty(reArea) ||
      _hasNonEmpty(malWeight) ||
      _hasNonEmpty(malBreed);

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'desc': description,
      'price': price,
      'negotiable': isNegotiablePrice,
      'phone': phone,
      'cat': category,
      'subCat': subCategory,
      'catOverridden': isCategoryUserOverridden,
      'loc': location,
      'cond': condition,
      'bargain': bargainAvailable,
      'exchange': canExchange,
      'delivery': hasDelivery,
      'images': imagePaths,
      'video': videoPath,
      'carBrand': carBrand,
      'carModel': carModel,
      'carYear': carYear,
      'carBody': carBody,
      'carTransmission': carTransmission,
      'carDrive': carDrive,
      'carFuel': carFuel,
      'carColor': carColor,
      'carMileage': carMileage,
      'carEngine': carEngine,
      'reRooms': reRooms,
      'reFloor': reFloor,
      'reArea': reArea,
      'malWeight': malWeight,
      'malBreed': malBreed,
    };
  }

  static String? _optString(dynamic v) {
    if (v == null) return null;
    final s = v.toString();
    return s.isEmpty ? null : s;
  }

  factory AdDraftData.fromJson(Map<String, dynamic> map) {
    final rawImages = map['images'];
    final images = rawImages is List
        ? rawImages
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    final isNegotiable = map['negotiable'] == true;
    final rawCat = map['cat']?.toString();
    final rawLoc = map['loc']?.toString();

    return AdDraftData(
      title: map['title']?.toString() ?? '',
      description: map['desc']?.toString() ?? '',
      price: isNegotiable ? '' : (map['price']?.toString() ?? ''),
      isNegotiablePrice: isNegotiable,
      phone: map['phone']?.toString() ?? '',
      category: (rawCat != null && rawCat.isNotEmpty) ? rawCat : 'all',
      subCategory: _optString(map['subCat']),
      isCategoryUserOverridden: map['catOverridden'] == true,
      location: (rawLoc != null && rawLoc.isNotEmpty) ? rawLoc : 'Чунджа',
      condition: _optString(map['cond']),
      bargainAvailable: map['bargain'] == true,
      canExchange: map['exchange'] == true,
      hasDelivery: map['delivery'] == true,
      imagePaths: images,
      videoPath: _optString(map['video']),
      carBrand: _optString(map['carBrand']),
      carModel: _optString(map['carModel']),
      carYear: _optString(map['carYear']),
      carBody: _optString(map['carBody']),
      carTransmission: _optString(map['carTransmission']),
      carDrive: _optString(map['carDrive']),
      carFuel: _optString(map['carFuel']),
      carColor: _optString(map['carColor']),
      carMileage: map['carMileage']?.toString() ?? '',
      carEngine: map['carEngine']?.toString() ?? '',
      reRooms: _optString(map['reRooms']),
      reFloor: _optString(map['reFloor']),
      reArea: map['reArea']?.toString() ?? '',
      malWeight: map['malWeight']?.toString() ?? '',
      malBreed: map['malBreed']?.toString() ?? '',
    );
  }
}

/// Синхронное и отказоустойчивое хранилище черновика объявления.
class AdDraftService {
  static const String draftKey = 'ad_draft';

  static AdDraftData? decodeDraft(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final draft = AdDraftData.fromJson(Map<String, dynamic>.from(decoded));
      return draft.hasMeaningfulContent ? draft : null;
    } catch (e) {
      debugPrint('[AdDraftService] Corrupt draft JSON ignored: $e');
      return null;
    }
  }

  static String encodeDraft(AdDraftData draft) => jsonEncode(draft.toJson());

  /// Мгновенное синхронное чтение черновика без гонок и задержек.
  static AdDraftData? loadSync() {
    try {
      final raw = StorageService.getString(draftKey);
      if (raw == null || raw.isEmpty) return null;
      final draft = decodeDraft(raw);
      if (draft == null) {
        clear();
      }
      return draft;
    } catch (e) {
      debugPrint('[AdDraftService] loadSync error: $e');
      return null;
    }
  }

  static Future<void> save(AdDraftData draft) async {
    try {
      if (!draft.hasMeaningfulContent) {
        await clear();
        return;
      }
      await StorageService.setString(draftKey, encodeDraft(draft));
    } catch (e) {
      debugPrint('[AdDraftService] save error: $e');
    }
  }

  static Future<void> clear() async {
    try {
      await StorageService.remove(draftKey);
    } catch (e) {
      debugPrint('[AdDraftService] clear error: $e');
    }
  }
}
