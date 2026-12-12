import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Необязательное обновление: новая версия вышла, но текущая ещё выше
/// минимально допустимой — можно продолжать пользоваться приложением.
class UpdateChangelog {
  final String storeUrl;
  final int latestVersionCode;
  final String latestVersionName;
  final Map<String, dynamic> changelogByLang;

  const UpdateChangelog({
    required this.storeUrl,
    required this.latestVersionCode,
    this.latestVersionName = '',
    required this.changelogByLang,
  });

  List<String> _parseRawLines(dynamic raw) {
    if (raw is List) {
      return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return raw.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    }
    return const [];
  }

  /// Список пунктов "что нового" для языка [lang]
  List<String> linesFor(String lang) {
    // 1. Прямой поиск по языку
    final directLines = _parseRawLines(changelogByLang[lang]);
    if (directLines.isNotEmpty) return directLines;

    // 2. Поиск по ключам RU / KK / UG (поддерживает и String, и List)
    dynamic fallbackRaw;
    if (lang.contains('Қазақ') || lang == 'kk') {
      fallbackRaw = changelogByLang['changelog_kk'] ?? changelogByLang['kk'] ?? changelogByLang['kz'];
    } else if (lang.contains('Уйғур') || lang == 'ug') {
      fallbackRaw = changelogByLang['changelog_ug'] ?? changelogByLang['ug'];
    } else {
      fallbackRaw = changelogByLang['changelog_ru'] ?? changelogByLang['ru'] ?? changelogByLang['Русский'];
    }

    final fallbackLines = _parseRawLines(fallbackRaw);
    if (fallbackLines.isNotEmpty) return fallbackLines;

    // 3. Резервный список изменений
    if (lang.contains('Қазақ') || lang == 'kk') {
      return const [
        'Жаңа мүмкіндіктер мен дизайн жаңартулары',
        'Тұрақтылық пен қауіпсіздік арттырылды',
        'Жұмыс жылдамдығы оңтайландырылды',
      ];
    } else if (lang.contains('Уйғур') || lang == 'ug') {
      return const [
        'يېڭى ئىقتىدارلار ۋە كۆرۈنمە يۈز يېڭىلاندى',
        'ئەپنىڭ مۇقىملىقى ۋە بىخەتەرلىكى يۇقىرى كۆتۈرۈلدى',
        'ئىشلەش سۈرئىتى ئەلالاشتۇرۇلدى',
      ];
    }

    return const [
      '⚡ Улучшена скорость загрузки и поиска',
      '🛡️ Повышена стабильность и безопасность',
      '📱 Оптимизирована производительность',
    ];
  }
}

class VersionCheckResult {
  /// Не null — версия ниже минимально допустимой, показываем ForceUpdateScreen.
  final String? forceUpdateStoreUrl;

  /// Не null — есть более новая версия, но необязательная к установке.
  final UpdateChangelog? optionalUpdate;

  const VersionCheckResult({this.forceUpdateStoreUrl, this.optionalUpdate});
}

/// Сервис проверки версий приложения и управления обновлениями
class VersionService {
  /// Текущий код сборки приложения
  static const int currentVersionCode = 5;

  /// Текущее имя версии приложения
  static const String currentVersionName = '1.0.2';

  /// Package name приложения
  static const String packageName = 'com.iqmarket.app';

  /// Пауза после нажатия "Позже", чтобы не беспокоить пользователя 24 часа.
  static const Duration dismissCooldown = Duration(hours: 24);
  static const String _kDismissedCodeKey = 'update_dismissed_version_code';
  static const String _kDismissedTimeKey = 'update_dismissed_timestamp_ms';

  /// Реактивный notifier: устраняет гонку между SplashScreen и HomeScreen
  /// при медленном мобильном интернете.
  static final ValueNotifier<UpdateChangelog?> optionalUpdateNotifier =
      ValueNotifier<UpdateChangelog?>(null);

  static String get defaultStoreUrl =>
      'https://play.google.com/store/apps/details?id=$packageName';

  static int? _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim());
    return null;
  }

  /// Проверяет, откладывал ли пользователь именно эту версию в последние 24 часа.
  static bool isDismissedRecently(
    int latestVersionCode, {
    int? dismissedCode,
    int? dismissedAtMs,
    DateTime? now,
  }) {
    int? code = dismissedCode;
    int? ts = dismissedAtMs;
    if (code == null && ts == null) {
      try {
        code = StorageService.getInt(_kDismissedCodeKey);
        ts = StorageService.getInt(_kDismissedTimeKey);
      } catch (_) {
        return false;
      }
    }
    if (code != latestVersionCode || ts == null) return false;
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final elapsedMs = nowMs - ts;
    return elapsedMs >= 0 && elapsedMs < dismissCooldown.inMilliseconds;
  }

  /// Запоминает отказ пользователя ("Позже") на 24 часа для указанной сборки.
  static Future<void> markOptionalUpdateDismissed(int latestVersionCode) async {
    try {
      await StorageService.setInt(_kDismissedCodeKey, latestVersionCode);
      await StorageService.setInt(
        _kDismissedTimeKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (e) {
      debugPrint('VersionService.markOptionalUpdateDismissed error: $e');
    }
  }

  /// Чистая логика оценки конфигурации версий из Firestore (удобно для unit-тестов).
  static VersionCheckResult evaluateVersionData(
    Map<String, dynamic> data, {
    int currentCode = currentVersionCode,
    bool respectCooldown = true,
    int? dismissedCode,
    int? dismissedAtMs,
    DateTime? now,
  }) {
    final minVersionCode = _toInt(data['min_version_code'] ?? data['min_supported_version_code']);
    final rawStoreUrl = (data['store_url'] as String?)?.trim() ?? '';
    final storeUrl = rawStoreUrl.isNotEmpty ? rawStoreUrl : defaultStoreUrl;

    // 1. Принудительное обновление (аварийный рубильник) — не зависит от cooldown
    if (minVersionCode != null && currentCode < minVersionCode) {
      return VersionCheckResult(forceUpdateStoreUrl: storeUrl);
    }

    // 2. Мягкое обновление
    final latestVersionCode = _toInt(data['latest_version_code']);
    final latestVersionName = (data['latest_version_name'] as String?)?.trim() ?? '';

    if (latestVersionCode != null && currentCode < latestVersionCode) {
      if (respectCooldown &&
          isDismissedRecently(
            latestVersionCode,
            dismissedCode: dismissedCode,
            dismissedAtMs: dismissedAtMs,
            now: now,
          )) {
        return const VersionCheckResult();
      }

      final changelogRaw = data['changelog'] ?? data;
      Map<String, dynamic> changelogMap = {};
      if (changelogRaw is Map) {
        changelogMap = Map<String, dynamic>.from(changelogRaw);
      }

      return VersionCheckResult(
        optionalUpdate: UpdateChangelog(
          storeUrl: storeUrl,
          latestVersionCode: latestVersionCode,
          latestVersionName: latestVersionName,
          changelogByLang: changelogMap,
        ),
      );
    }

    return const VersionCheckResult();
  }

  /// Проверяет конфигурацию версий в Firestore (одним быстрым запросом с таймаутом)
  static Future<VersionCheckResult> checkVersion({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    try {
      final data = await fetchRawVersionConfig(timeout: timeout);
      if (data == null) return const VersionCheckResult();
      return evaluateVersionData(data);
    } catch (e) {
      debugPrint('VersionService non-fatal error: $e');
      return const VersionCheckResult();
    }
  }

  /// Единый запуск страницы приложения в Google Play (market:// с веб-фоллбеком).
  static Future<void> launchStore([String? customUrl]) async {
    final cleanCustom = customUrl?.trim() ?? '';
    final isPlayStoreUrl = cleanCustom.isEmpty || cleanCustom.contains('play.google.com');
    final marketUri = Uri.parse('market://details?id=$packageName');
    final webUri = Uri.parse(cleanCustom.isNotEmpty ? cleanCustom : defaultStoreUrl);

    if (isPlayStoreUrl) {
      try {
        if (await canLaunchUrl(marketUri)) {
          await launchUrl(marketUri, mode: LaunchMode.externalApplication);
          return;
        }
      } catch (e) {
        debugPrint('VersionService: could not launch market scheme: $e');
      }
    }

    try {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('VersionService: could not launch store URL: $e');
    }
  }

  /// Чтение сырого документа конфигурации версий для проверки или админки.
  static Future<Map<String, dynamic>?> fetchRawVersionConfig({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    DocumentSnapshot<Map<String, dynamic>> doc = await FirebaseFirestore.instance
        .collection('app_config')
        .doc('version_info')
        .get()
        .timeout(timeout);

    if (!doc.exists || doc.data() == null) {
      doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('version')
          .get()
          .timeout(timeout);
    }

    if (!doc.exists) return null;
    return doc.data();
  }

  /// Сохранение конфигурации обновлений из админ-панели в Firestore.
  static Future<void> saveVersionConfig({
    required int latestVersionCode,
    required String latestVersionName,
    required int minVersionCode,
    required String storeUrl,
    required String changelogRu,
    required String changelogKk,
    required String changelogUg,
  }) async {
    if (latestVersionCode < 1) {
      throw ArgumentError('Код последней версии должен быть >= 1');
    }
    if (minVersionCode < 1) {
      throw ArgumentError('Минимальный код версии должен быть >= 1');
    }
    if (minVersionCode > latestVersionCode) {
      throw ArgumentError('Минимальная версия не может быть выше последней');
    }

    final cleanStoreUrl = storeUrl.trim().isNotEmpty ? storeUrl.trim() : defaultStoreUrl;
    await FirebaseFirestore.instance.collection('app_config').doc('version_info').set({
      'latest_version_code': latestVersionCode,
      'latest_version_name': latestVersionName.trim(),
      'min_version_code': minVersionCode,
      'min_supported_version_code': minVersionCode,
      'store_url': cleanStoreUrl,
      'changelog_ru': changelogRu.trim(),
      'changelog_kk': changelogKk.trim(),
      'changelog_ug': changelogUg.trim(),
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
