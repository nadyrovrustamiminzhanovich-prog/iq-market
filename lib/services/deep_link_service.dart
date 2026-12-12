import 'dart:async';
import 'package:flutter/material.dart';
import 'package:app_links/app_links.dart';
import 'package:intl/intl.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/screens/product_details_screen.dart';

/// Сервис глубоких ссылок (Deep Linking & Universal Links) для IQ-Market.
/// Генерирует кликабельные веб-ссылки и мгновенно открывает нужное объявление
/// при переходе из WhatsApp, Telegram, браузера или соцсетей.
class DeepLinkService {
  static const String baseWebUrl = 'https://iq-market-3dc07.web.app';
  static final AppLinks _appLinks = AppLinks();
  static StreamSubscription<Uri>? _linkSubscription;
  static GlobalKey<NavigatorState>? _navigatorKey;
  static String? _lastHandledAdId;
  static DateTime? _lastHandledTime;

  /// Создать прямую веб-ссылку на объявление
  static String createAdShareUrl(String adId) {
    return '$baseWebUrl/ad?id=$adId';
  }

  /// Сформировать подробный и красивый текст для отправки в мессенджеры с прямой кликабельной ссылкой
  static String formatShareMessage({required AdModel ad, required String lang}) {
    final String shareUrl = createAdShareUrl(ad.id);
    // Важно проверять «Бюро находок» ДО «Отдам даром», чтобы не показывать цену/Бесплатно.
    final bool isLostFound = ad.category == 'Бюро находок';
    final bool isFree = !isLostFound && ad.category == 'Отдам даром';

    final String freeLabel = lang == 'Уйғурчә'
        ? 'Һәқсиз'
        : (lang == 'Қазақша' ? 'Тегін' : 'Бесплатно');
    final String negotiableLabel = lang == 'Уйғурчә'
        ? 'Келишимлик'
        : (lang == 'Қазақша' ? 'Келісімді' : 'Договорная');

    final String priceFormatted = ad.price > 0
        ? '${NumberFormat.decimalPattern('ru').format(ad.price.toInt())} ₸'
        : (isFree ? freeLabel : negotiableLabel);
    final String location = (ad.location.isEmpty || ad.location == 'Шонжы') ? 'Чунджа' : ad.location;

    // Подготавливаем краткое описание (до 160 символов)
    String shortDesc = '';
    final cleanDesc = ad.description.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleanDesc.isNotEmpty) {
      shortDesc = cleanDesc.length > 160 ? '${cleanDesc.substring(0, 160).trim()}...' : cleanDesc;
    }

    if (lang == 'Уйғурчә') {
      final buffer = StringBuffer();
      buffer.writeln('🛍️ IQ-Market | ${ad.title}');
      if (!isLostFound) {
        buffer.writeln('💰 Баһаси: $priceFormatted');
      }
      if (ad.category.isNotEmpty && ad.category != 'Все' && ad.category != 'Другое') {
        buffer.writeln('📁 Категорийә: ${ad.category}');
      }
      if (ad.condition != null && ad.condition!.isNotEmpty && ad.condition != 'Все') {
        buffer.writeln('✨ Ҳалити: ${ad.condition}');
      }
      buffer.writeln('📍 Шәһәр: $location');

      final extras = <String>[];
      if (ad.isBargainAllowed) extras.add('🤝 Келишкән баһа бар');
      if (ad.canExchange) extras.add('🔄 Алма техниси бар');
      if (ad.hasDelivery) extras.add('🚚 Йәткүзүш бар');
      if (extras.isNotEmpty) {
        buffer.writeln('Шәртлири: ${extras.join(' • ')}');
      }

      if (shortDesc.isNotEmpty) {
        buffer.writeln('\n📝 $shortDesc');
      }

      buffer.writeln('\n👉 Сүрәтләрни вә толуқ мәлуматни IQ-Market-тин көрүш:\n$shareUrl');
      return buffer.toString().trim();
    } else if (lang == 'Қазақша') {
      final buffer = StringBuffer();
      buffer.writeln('🛍️ IQ-Market | ${ad.title}');
      if (!isLostFound) {
        buffer.writeln('💰 Бағасы: $priceFormatted');
      }
      if (ad.category.isNotEmpty && ad.category != 'Все' && ad.category != 'Другое') {
        buffer.writeln('📁 Санат: ${ad.category}');
      }
      if (ad.condition != null && ad.condition!.isNotEmpty && ad.condition != 'Все') {
        buffer.writeln('✨ Жағдайы: ${ad.condition}');
      }
      buffer.writeln('📍 Қала: $location');

      final extras = <String>[];
      if (ad.isBargainAllowed) extras.add('🤝 Саудаласу бар');
      if (ad.canExchange) extras.add('🔄 Айырбас бар');
      if (ad.hasDelivery) extras.add('🚚 Жеткізу бар');
      if (extras.isNotEmpty) {
        buffer.writeln('Шарттары: ${extras.join(' • ')}');
      }

      if (shortDesc.isNotEmpty) {
        buffer.writeln('\n📝 $shortDesc');
      }

      buffer.writeln('\n👉 Фото мен толық ақпаратты IQ-Market-тен көру:\n$shareUrl');
      return buffer.toString().trim();
    } else {
      final buffer = StringBuffer();
      buffer.writeln('🛍️ IQ-Market | ${ad.title}');
      if (!isLostFound) {
        buffer.writeln('💰 Цена: $priceFormatted');
      }
      if (ad.category.isNotEmpty && ad.category != 'Все' && ad.category != 'Другое') {
        buffer.writeln('📁 Категория: ${ad.category}');
      }
      if (ad.condition != null && ad.condition!.isNotEmpty && ad.condition != 'Все') {
        buffer.writeln('✨ Состояние: ${ad.condition}');
      }
      buffer.writeln('📍 Город: $location');

      final extras = <String>[];
      if (ad.isBargainAllowed) extras.add('🤝 Торг есть');
      if (ad.canExchange) extras.add('🔄 Обмен есть');
      if (ad.hasDelivery) extras.add('🚚 Есть доставка');
      if (extras.isNotEmpty) {
        buffer.writeln('Условия: ${extras.join(' • ')}');
      }

      if (shortDesc.isNotEmpty) {
        buffer.writeln('\n📝 $shortDesc');
      }

      buffer.writeln('\n👉 Смотреть фото и подробности в IQ-Market:\n$shareUrl');
      return buffer.toString().trim();
    }
  }

  /// Инициализация прослушивания входящих ссылок
  static Future<void> init(GlobalKey<NavigatorState> navKey) async {
    _navigatorKey = navKey;

    try {
      // 1. Проверяем ссылку при холодном старте приложения (terminated state)
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        debugPrint('[DeepLinkService] Initial URI received: $initialUri');
        _processUri(initialUri);
      }

      // 2. Слушаем входящие ссылки в реальном времени (из фона / во время работы)
      _linkSubscription?.cancel();
      _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
        debugPrint('[DeepLinkService] Stream URI received: $uri');
        _processUri(uri);
      }, onError: (err) {
        debugPrint('[DeepLinkService] URI stream error: $err');
      });
    } catch (e) {
      debugPrint('[DeepLinkService] Initialization error: $e');
    }
  }

  static final RegExp _validAdIdRegex = RegExp(r'^[a-zA-Z0-9_-]{1,128}$');

  /// Извлекает и валидирует adId из URI глубокой ссылки (https или iqmarket://).
  /// Возвращает null для прокси-URL картинок (og-image.jpg, image, og_image=1).
  static String? extractAdIdFromUri(Uri uri) {
    if (uri.queryParameters['og_image'] == '1') return null;

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.any((s) => s == 'og-image.jpg' || s == 'image')) {
      return null;
    }

    String? adId;
    if (uri.queryParameters.containsKey('id')) {
      adId = uri.queryParameters['id'];
    } else if (segments.isNotEmpty) {
      final adIndex = segments.indexOf('ad');
      if (adIndex != -1 && adIndex + 1 < segments.length) {
        adId = segments[adIndex + 1];
      } else if (segments.length == 1 && uri.host == 'ad') {
        adId = segments[0];
      }
    }

    if (adId == null) return null;
    final cleanId = adId.trim();
    if (!_validAdIdRegex.hasMatch(cleanId)) return null;
    return cleanId;
  }

  /// Извлечение ID объявления и открытие экрана товара
  static void _processUri(Uri uri) {
    final cleanId = extractAdIdFromUri(uri);
    if (cleanId == null) return;

    // Защита от дублирующей навигации при многократных ивентах одного и того же URI
    final now = DateTime.now();
    if (_lastHandledAdId == cleanId &&
        _lastHandledTime != null &&
        now.difference(_lastHandledTime!).inSeconds < 2) {
      return;
    }
    _lastHandledAdId = cleanId;
    _lastHandledTime = now;

    _openAdScreen(cleanId);
  }

  /// Загрузка объявления и навигация к ProductDetailsScreen
  static Future<void> _openAdScreen(String adId) async {
    try {
      debugPrint('[DeepLinkService] Fetching ad for deep link: $adId');
      final ad = await AdService.getAdById(adId);

      NavigatorState? navState = _navigatorKey?.currentState;
      for (int attempt = 0; navState == null && attempt < 20; attempt++) {
        await Future.delayed(const Duration(milliseconds: 300));
        navState = _navigatorKey?.currentState;
      }
      if (navState == null) {
        debugPrint('[DeepLinkService] NavigatorState not ready after 6s, aborting deep link.');
        return;
      }

      final savedLang = StorageService.getString('app_lang') ?? 'Русский';

      if (ad == null) {
        debugPrint('[DeepLinkService] Ad $adId not found in Firestore.');
        if (navState.context.mounted) {
          final msg = savedLang == 'Уйғурчә'
              ? 'Елан тепилмиди яки өчүрүлгән'
              : (savedLang == 'Қазақша'
                  ? 'Хабарландыру табылмады немесе жойылған'
                  : 'Объявление не найдено или было удалено');
          ScaffoldMessenger.maybeOf(navState.context)?.showSnackBar(
            SnackBar(content: Text(msg)),
          );
        }
        return;
      }

      navState.push(
        MaterialPageRoute(
          builder: (_) => ProductDetailsScreen(
            ad: ad,
            lang: savedLang,
            onReport: (_) {},
            heroPrefix: 'deeplink_',
          ),
        ),
      );
    } catch (e) {
      debugPrint('[DeepLinkService] Error navigating to ad $adId: $e');
    }
  }

  static void dispose() {
    _linkSubscription?.cancel();
    _linkSubscription = null;
  }
}
