import 'dart:io';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:video_compress/video_compress.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/ad_viewer_model.dart';
import 'package:iqmarket/models/ad_photo_entry.dart';
import 'package:iqmarket/services/analytics_service.dart';
import 'package:iqmarket/services/file_service.dart';
import 'package:iqmarket/services/notification_service.dart';
import 'package:iqmarket/services/gemini_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/services/network_service.dart';
import 'package:iqmarket/services/telegram_bot_service.dart';
import 'package:iqmarket/services/fallback_moderation_keywords.dart';
import 'package:iqmarket/services/device_identity_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/feed_cache_service.dart';
import 'package:iqmarket/utils/fuzzy_matcher.dart';
import 'package:iqmarket/utils/search_normalizer.dart';

// Отдельный тип вместо обычного Exception с текстом: ниже по стеку код
// различает "это дубликат объявления" от прочих сбоев checkAdFingerprint по
// ТИПУ, а не по подстроке в e.toString() — раньше сравнивался жёстко русский
// текст сообщения, и проверка тихо переставала бы работать для
// казахского/уйгурского интерфейса после локализации этого сообщения.
class _DuplicateAdException implements Exception {
  final String message;
  _DuplicateAdException(this.message);
  @override
  String toString() => message;
}

class AdService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static CollectionReference get _adsCollection => _db.collection('ads');

  /// Высокоуровневый метод для загрузки медиа и публикации объявления
  static Future<String> uploadAndPublishAd({
    required String title,
    required String description,
    required String price,
    required String category,
    required String location,
    required List<File> images,
    List<String>? existingImages,
    List<String>? orderedImageSlots,
    File? video,
    String? existingVideoUrl,
    String? condition,
    bool bargain = false,
    bool exchange = false,
    bool delivery = false,
    Map<String, dynamic>? extraFields,
    String? initialAdId,
    Function(String)? onStatusUpdate,
    required String lang,
    required String userPhone,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception(TranslationService.t('ad_err_not_authenticated', lang));

    // 0. Rate-limit: только для НОВЫХ объявлений (не редактирования), до сжатия
    // фото и загрузки — чтобы не тратить впустую ресурсы, если лимит исчерпан.
    if (initialAdId == null) {
      try {
        final rateLimitCallable = FirebaseFunctions.instance.httpsCallable('checkAdRateLimit');
        await rateLimitCallable.call();
      } on FirebaseFunctionsException catch (e) {
        if (e.code == 'resource-exhausted') {
          throw Exception(e.message ?? TranslationService.t('ad_err_rate_limit', lang));
        }
        debugPrint('[AdService] checkAdRateLimit error (fail-open): ${e.message}');
      } catch (e) {
        debugPrint('[AdService] checkAdRateLimit general error (fail-open): $e');
      }
    }

    // 1. Умное адаптивное сжатие фото перед проверкой ИИ и загрузкой!
    final List<File> compressedImages = [];
    final List<File> tempFilesToCleanup = [];

    try {
      for (int i = 0; i < images.length; i++) {
        if (onStatusUpdate != null) onStatusUpdate('Сжатие фото ${i + 1}/${images.length}...');
        final file = images[i];
        try {
          final compressed = await FileService.compressForPreset(
            file,
            ImageCompressionPreset.adPhoto,
          );
          compressedImages.add(compressed);
          if (compressed.path != file.path) {
            tempFilesToCleanup.add(compressed);
          }
        } catch (e) {
          debugPrint('[AdService] Image compression error: $e');
          compressedImages.add(file); // fallback
        }
      }

    // ─────────────────────────────────────────────────────────────
    // 2. ИИ-Модерация (уже на сжатых фото)
    // Архитектура обработки ошибок:
    //   • Таймаут / сеть  → retry раз → APPROVED (fail-open) + Crashlytics non-fatal
    //   • Парсинг (нестандартный ответ) → MANUAL_REVIEW + Crashlytics non-fatal
    //   • Квота / сервис недоступен    → MANUAL_REVIEW + Analytics moderation_service_down
    //   • Перед любым fail-open  → offline-фильтр стоп-слов
    // ─────────────────────────────────────────────────────────────
    if (onStatusUpdate != null) onStatusUpdate('Проверка модерации ИИ...');

    final _userId = user.uid;
    String moderationVerdict = 'APPROVED'; // дефолт fail-open

    try {
      final gemini = GeminiService();
      gemini.init(lang);

      // Первая попытка — с таймаутом 20с
      final result = await gemini
          .checkContent(title, description, compressedImages)
          .timeout(const Duration(seconds: 20));

      moderationVerdict = _parseModerationResult(result);

    } on TimeoutException catch (e, stack) {
      // ─── ТАЙМАУТ: ретрай один раз, затем fail-open ───
      debugPrint('[AdService] Gemini timeout (attempt 1), retrying...');
      try {
        final gemini2 = GeminiService();
        gemini2.init(lang);
        final retryResult = await gemini2
            .checkContent(title, description, compressedImages)
            .timeout(const Duration(seconds: 25));
        moderationVerdict = _parseModerationResult(retryResult);
        debugPrint('[AdService] Retry succeeded: $moderationVerdict');
        
        // Ретрай успешен -> логируем первую ошибку с retrySucceeded: true
        AnalyticsService.logModerationAiFailure(
          error: e,
          stack: stack,
          errorType: 'timeout',
          adId: initialAdId ?? '',
          userId: _userId,
          verdict: moderationVerdict,
          retrySucceeded: true,
        );
      } on TimeoutException catch (e2, stack2) {
        // Оба попытки истекли — offline-фильтр + fail-open
        moderationVerdict = _offlineFallbackVerdict(title, description);
        AnalyticsService.logModerationAiFailure(
          error: e2,
          stack: stack2,
          errorType: 'timeout',
          adId: initialAdId ?? '',
          userId: _userId,
          verdict: moderationVerdict,
          retrySucceeded: false,
        );
      } catch (e2, stack2) {
        // Ретрай вернул другую ошибку — обрабатываем как сетевую
        moderationVerdict = _offlineFallbackVerdict(title, description);
        AnalyticsService.logModerationAiFailure(
          error: e2,
          stack: stack2,
          errorType: _classifyNetworkError(e2),
          adId: initialAdId ?? '',
          userId: _userId,
          verdict: moderationVerdict,
          retrySucceeded: false,
        );
      }

    } catch (e, stack) {
      // ─── ОСТАЛЬНЫЕ ОШИБКИ: классифицируем ───
      final errorType = _classifyNetworkError(e);

      if (errorType == 'quota' || errorType == 'service_unavailable') {
        // Полный отказ сервиса — запрос админа в Analytics
        moderationVerdict = _offlineFallbackVerdict(title, description);
        // Если offline-фильтр не поймал — всё равно отправляем на ручную
        if (moderationVerdict == 'APPROVED') moderationVerdict = 'MANUAL_REVIEW';
        AnalyticsService.logModerationServiceDown(
          reason: errorType,
          adId: initialAdId ?? '',
          userId: _userId,
        );
      } else if (errorType == 'parse_error') {
        // Нестандартный ответ Gemini — подозрительно, может быть prompt injection
        moderationVerdict = 'MANUAL_REVIEW';
      } else {
        // Сетевая / неизвестная — offline-фильтр + fail-open
        moderationVerdict = _offlineFallbackVerdict(title, description);
      }

      AnalyticsService.logModerationAiFailure(
        error: e,
        stack: stack,
        errorType: errorType,
        adId: initialAdId ?? '',
        userId: _userId,
        verdict: moderationVerdict,
        retrySucceeded: false,
      );
    }

    if (moderationVerdict.startsWith('REJECTED')) {
      final reason = moderationVerdict.replaceFirst('REJECTED:', '').trim();
      
      // Отправляем уведомление админу в Телеграм о попытке публикации запрещенного контента
      try {
        final authorName = user.displayName ?? 'Пользователь';
        await TelegramBotService.notifyAdminNewAd(
          adId: initialAdId ?? 'rejected_by_ai',
          title: title,
          price: price,
          category: category,
          userName: authorName,
          reason: '🚫 ЗАБЛОКИРОВАНО ИИ: ${reason.isEmpty ? "Нарушение политики контента" : reason}',
          description: description,
          imageUrls: const [],
        );
      } catch (tgEx) {
        debugPrint('[AdService] Failed to notify admin of rejected ad: $tgEx');
      }

      final localizedReason = reason.isEmpty ? TranslationService.t('ad_err_ai_rejected_generic_reason', lang) : reason;
      throw Exception('${TranslationService.t('ad_err_ai_rejected_prefix', lang)}$localizedReason');
    }

    // 3. Загрузка pre-compressed фото в Firebase Storage
    final List<String> newlyUploadedUrls = [];
    List<String> imageUrls = [];
    String? videoUrl;

    try {
      for (int i = 0; i < compressedImages.length; i++) {
        if (onStatusUpdate != null) onStatusUpdate('Загрузка фото ${i + 1}/${compressedImages.length}...');
        final file = compressedImages[i];
        final url = await FileService.uploadFile(file, 'ads/$_userId/images');
        if (url != null) {
          imageUrls.add(url);
          newlyUploadedUrls.add(url);
        } else {
          throw Exception('${TranslationService.t('ad_err_photo_upload', lang)} ${i + 1}');
        }
      }

      // 3. Загрузка оптимизированного видео
      int? videoDurationSeconds;
      if (video != null) {
        // Для бейджа длительности на карточке в ленте. Тем же округлением
        // вверх, что и в video_trimmer_screen.dart (не усекать) — иначе
        // 14.8с ролик показал бы "0:14" вместо честных "0:15".
        try {
          final info = await VideoCompress.getMediaInfo(video.path);
          final ms = info.duration;
          if (ms != null && ms > 0) {
            videoDurationSeconds = (ms / 1000).ceil();
          }
        } catch (e) {
          debugPrint('[AdService] Failed to read video duration: $e');
        }

        const int maxVideoSizeBytes = 15 * 1024 * 1024;
        final int videoBytes = await video.length();
        if (videoBytes > maxVideoSizeBytes) {
          throw Exception(TranslationService.t('errVideoTooLarge', lang));
        }

        if (onStatusUpdate != null) onStatusUpdate('Загрузка видео...');
        videoUrl = await FileService.uploadFile(video, 'ads/$_userId/videos');
        if (videoUrl != null) {
          newlyUploadedUrls.add(videoUrl);
        } else {
          // Как и с фото (см. выше): FileService.uploadFile после 3 неудачных
          // попыток возвращает null, а не бросает исключение. Раньше это
          // молча продолжало выполнение с videoUrl == null, который потом
          // безусловно уходил в AdModel.toMap() → .update() и СТИРАЛ
          // video_url в Firestore — тот же класс бага, что и 6ce8801, но
          // на пути явной замены видео на плохой сети. Бросаем исключение,
          // чтобы вся публикация упала (как для фото) и попала в общий catch
          // ниже с очисткой уже загруженных файлов — вместо тихой потери видео.
          throw Exception(TranslationService.t('ad_err_video_upload', lang));
        }

        // Если нет ни новых, ни старых фотографий — сгенерируем обложку из видео
        if (imageUrls.isEmpty && (existingImages == null || existingImages.isEmpty)) {
          try {
            if (onStatusUpdate != null) onStatusUpdate('Создание обложки из видео...');
            final thumbnailFile = await VideoCompress.getFileThumbnail(
              video.path,
              quality: 75,
              position: 100, // 100ms is safer than -1 which often fails
            );
            final compressedThumb = await FileService.compressForPreset(
              thumbnailFile,
              ImageCompressionPreset.adPhoto,
            );
            if (compressedThumb.path != thumbnailFile.path) {
              tempFilesToCleanup.add(compressedThumb);
            }
            final thumbnailUrl = await FileService.uploadFile(compressedThumb, 'ads/$_userId/images');
            if (thumbnailUrl != null) {
              imageUrls.add(thumbnailUrl);
              newlyUploadedUrls.add(thumbnailUrl);
              debugPrint('[AdService] Generated video thumbnail: $thumbnailUrl');
            }
          } catch (e) {
            debugPrint('[AdService] Failed to generate video thumbnail: $e');
          }
        }
      } else {
        // Редактирование без нового видео: PostAdScreen передаёт
        // existingVideoUrl = null явно, только если пользователь сам нажал
        // "удалить видео" — иначе там всегда исходный ad.videoUrl. Без этой
        // ветки любое редактирование объявления (даже правки одной цены)
        // молча стирало video_url в Firestore, потому что update() пишет
        // null как реальное значение поля, а не "не трогать".
        videoUrl = existingVideoUrl;
      }

      // 4. Подготовка данных и вызов Серверной верификации отпечатков
      final String savedAdId = initialAdId ?? _adsCollection.doc().id;
      final userData = await UserService.getUserById(user.uid);
      final isAdmin = userData?.accountType == 'admin';

      // Исходная активность и статус на основе ИИ-модерации
      bool finalActive = moderationVerdict == 'APPROVED' || isAdmin;
      String finalStatus = finalActive ? 'active' : 'pending';
      bool multiAccountSuspected = false;

      // Итоговый порядок фото с учётом перестановки пользователем
      final List<String> finalOrderedImages = AdPhotoOrderHelper.mergeOrderedImages(
        orderedSlots: orderedImageSlots,
        existingImages: existingImages,
        uploadedNewUrls: imageUrls,
      );

      // Если ИИ одобрил объявление (и пользователь не админ), проверяем на дубликаты
      if (finalActive && !isAdmin) {
        if (onStatusUpdate != null) onStatusUpdate('Проверка на дубликаты...');
        try {
          final callable = FirebaseFunctions.instance.httpsCallable('checkAdFingerprint');
          final installId = await DeviceIdentityService.getInstallId();

          final response = await callable.call({
            'title': title,
            'description': description,
            'imagePaths': finalOrderedImages,
            'adId': savedAdId,
            'installId': installId,
          });

          final String serverVerdict = response.data['verdict'] ?? 'CLEAN';
          multiAccountSuspected = response.data['multiAccountSuspected'] == true;
          if (serverVerdict == 'MANUAL_REVIEW') {
            // Если найден дубль у другого пользователя — отправляем на ручную проверку
            finalActive = false;
            finalStatus = 'pending';
            debugPrint('[AdService] Ad fingerprint marked as MANUAL_REVIEW by server.');
          }
        } on FirebaseFunctionsException catch (e, stack) {
          if (e.code == 'already-exists') {
            throw _DuplicateAdException(TranslationService.t('ad_err_duplicate', lang));
          }
          // Fail-open логирование сбоя проверки на дубликаты
          AnalyticsService.logFingerprintCheckFailure(
            error: e,
            stack: stack,
            adId: savedAdId,
            userId: _userId,
            errorCode: e.code,
          );
          debugPrint('[AdService] checkAdFingerprint error (fail-open): ${e.message}');
        } catch (e, stack) {
          if (e is _DuplicateAdException) {
            rethrow;
          }
          // Fail-open логирование общего сбоя
          AnalyticsService.logFingerprintCheckFailure(
            error: e,
            stack: stack,
            adId: savedAdId,
            userId: _userId,
            errorCode: 'unknown_exception',
          );
          debugPrint('[AdService] checkAdFingerprint general error (fail-open): $e');
        }
      }

      // Get original ad owner & stats if editing (to prevent changing userId and failing firestore rules)
      String finalUserId = user.uid;
      String finalUserName = user.displayName ?? 'Пользователь';
      String finalUserEmail = user.email ?? '';
      String finalUserPhone = userPhone;
      int existingViews = 0;
      int existingFavorites = 0;
      DateTime? existingExpiresAt;
      bool existingNotifiedExpiry = false;
      bool wasAdminRejected = false;
      List<String> oldImageUrlsForCleanup = [];
      String? oldVideoUrlForCleanup;

      if (initialAdId != null) {
        try {
          final existingAdDoc = await _adsCollection.doc(initialAdId).get();
          if (existingAdDoc.exists) {
            final existingData = existingAdDoc.data() as Map<String, dynamic>?;
            if (existingData != null) {
              final rawOldImages = existingData['images'];
              if (rawOldImages is List) {
                oldImageUrlsForCleanup = rawOldImages.whereType<String>().toList();
              }
              oldVideoUrlForCleanup = existingData['videoUrl'] as String?;
              if (existingData.containsKey('userId')) finalUserId = existingData['userId'];
              if (existingData.containsKey('userName')) finalUserName = existingData['userName'] ?? finalUserName;
              if (existingData.containsKey('userEmail')) finalUserEmail = existingData['userEmail'] ?? finalUserEmail;
              // Если правит НЕ настоящий владелец (админ зашёл поправить чужое
              // объявление), номер телефона из формы — это номер АДМИНА
              // (PostAdScreen подставляет его из профиля редактирующего, пока
              // не подгрузится сам ad.userPhone). Без этой проверки объявление
              // после сохранения админом осталось бы с телефоном админа —
              // ровно тот "след", которого быть не должно.
              if (finalUserId != user.uid) {
                final existingPhone = existingData['userPhone'] as String?;
                if (existingPhone != null && existingPhone.isNotEmpty) {
                  finalUserPhone = existingPhone;
                }
              }
              existingViews = existingData['views'] ?? 0;
              existingFavorites = existingData['favorites'] ?? 0;
              // Правка объявления — не публикация нового: срок действия и
              // флаг "уже предупредили о скором истечении" обязаны пережить
              // редактирование как есть, иначе обычная правка цены бесплатно
              // продлевает объявление ещё на 30 дней при каждом сохранении.
              existingExpiresAt = (existingData['expiresAt'] as Timestamp?)?.toDate();
              existingNotifiedExpiry = existingData['notifiedExpiry'] ?? false;
              wasAdminRejected = existingData['status'] == 'rejected';
              // Длительность видео-бейджа тоже приходит только при новой
              // загрузке видео — при сохранении без нового видео берём
              // сохранённое значение, иначе бейдж "0:14" на карточке в ленте
              // пропал бы вместе с (ошибочно обнуляемым) video_url.
              if (video == null) {
                videoDurationSeconds = existingData['videoDurationSeconds'] is int
                    ? existingData['videoDurationSeconds'] as int
                    : null;
              }
            }
          }
        } catch (e) {
          debugPrint('[AdService] Error fetching original ad owner: $e');
        }
      }

      // Объявление, которое вручную отклонил админ (rejectAd, статус 'rejected'
      // на существующем документе — этот статус ИИ никогда сам не проставляет,
      // при отклонении ИИ на этапе публикации документ вообще не создаётся, см.
      // выше), обязано пройти повторную РУЧНУЮ проверку — даже если владелец
      // переоткрыл «Редактировать» и нажал «Опубликовать», не изменив ни
      // символа. Админ отклоняет по причинам, которые ИИ в принципе не ловит
      // (мошенничество, дубликат, разбирательство по жалобе) — тот же текст
      // снова пройдёт ИИ-модерацию и без этой проверки мгновенно возвращался
      // бы в активные, полностью в обход решения администратора. Не применяем
      // к самому админу — если объявление редактирует и публикует он сам,
      // его решение и есть ручная проверка.
      if (wasAdminRejected && !isAdmin) {
        finalActive = false;
        finalStatus = 'pending';
      }

      // 🔒 Auto-sync phone number to user profile in Firestore (only if creator is editing)
      if (userPhone.isNotEmpty && finalUserId == user.uid) {
        try {
          final uid = user.uid;
          final userDocRef = _db.collection('users').doc(uid);
          await userDocRef.collection('private').doc('contact').set({
            'phone': userPhone,
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          debugPrint('[AdService] Auto-synced phone to profile: $userPhone');
        } catch (e) {
          debugPrint('[AdService] Auto-sync phone to profile failed: $e');
        }
      }

      final adModel = AdModel(
        id: savedAdId,
        title: title,
        description: description,
        price: double.tryParse(price.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0,
        category: category,
        images: finalOrderedImages,
        videoUrl: videoUrl,
        videoDurationSeconds: videoDurationSeconds,
        userId: finalUserId,
        userName: finalUserName,
        userEmail: finalUserEmail,
        userPhone: finalUserPhone,
        timestamp: DateTime.now(),
        views: existingViews,
        favoritesCount: existingFavorites,
        location: location,
        condition: condition,
        isBargainAllowed: bargain,
        canExchange: exchange,
        hasDelivery: delivery,
        active: finalActive,
        status: finalStatus,
        extraFields: extraFields,
        expiresAt: existingExpiresAt ?? DateTime.now().add(const Duration(days: 30)),
        notifiedExpiry: initialAdId != null ? existingNotifiedExpiry : false,
        multiAccountSuspected: multiAccountSuspected,
      );

      // 5. Сохранение
      if (onStatusUpdate != null) onStatusUpdate('Сохранение...');
      if (initialAdId != null) {
        await updateAd(initialAdId, adModel.toMap());
        // Best-effort уборка файлов, которые реально ушли из объявления при
        // этой правке (убрали фото / заменили или удалили видео) — раньше
        // очистка была только при полном удалении объявления (deleteAd), а
        // при обычном редактировании старые файлы просто оставались в
        // Storage навсегда. Обязательно ПОСЛЕ успешного updateAd(): если
        // сначала удалить файлы, а потом запись в Firestore упадёт,
        // объявление осталось бы ссылаться на уже несуществующие файлы —
        // тот же класс риска, что и в eb85596/6ce8801, только в обратную
        // сторону (там рано теряли ссылку, тут рано потеряли бы сам файл).
        final keptImages = adModel.images.toSet();
        final orphanedImages = oldImageUrlsForCleanup.where((u) => !keptImages.contains(u)).toList();
        if (orphanedImages.isNotEmpty) {
          FileService.deleteMultipleFiles(orphanedImages);
        }
        if (oldVideoUrlForCleanup != null &&
            oldVideoUrlForCleanup.isNotEmpty &&
            oldVideoUrlForCleanup != adModel.videoUrl) {
          FileService.deleteFile(oldVideoUrlForCleanup);
        }
      } else {
        await createAd(adModel, customId: savedAdId);
      }

      if (finalActive) {
        FeedCacheService.prependOrUpdateAdInCache(adModel);
      }

      // 📣 X10 NOTIFICATION: Отправляем уведомление админу в Телеграм для всех новых и обновленных объявлений
      if (savedAdId.isNotEmpty) {
        try {
          final displayTitle = initialAdId != null ? '🔄 [ОБНОВЛЕНО] $title' : title;
          if (finalActive) {
            // Если одобрено ИИ — отправляем информационное уведомление с кнопкой "Отклонить"
            await TelegramBotService.notifyAdminAdAutoApproved(
              adId: savedAdId,
              title: displayTitle,
              price: price,
              category: category,
              userName: adModel.userName,
              description: description,
              imageUrls: adModel.images,
            );
          } else {
            // Если требует ручной модерации — отправляем алерт на ручную проверку (кнопки "Одобрить"/"Отклонить")
            await TelegramBotService.notifyAdminNewAd(
              adId: savedAdId,
              title: displayTitle,
              price: price,
              category: category,
              userName: adModel.userName,
              reason: wasAdminRejected
                  ? '🔁 Повторная публикация РАНЕЕ ОТКЛОНЁННОГО вручную объявления — ИИ пропускает автоматически, требуется решение админа.'
                  : '🤖 ИИ или правила запросили ручную проверку (MANUAL_REVIEW).',
              description: description,
              imageUrls: adModel.images,
            );
          }
        } catch (e) {
          debugPrint('[AdService] Failed to notify admin via Telegram: $e');
        }
      }

      return savedAdId;
    } catch (e) {
      // 🔒 Senior Orphaned File Cleanup: Delete any newly uploaded files if publication process fails mid-way
      if (newlyUploadedUrls.isNotEmpty) {
        debugPrint('[AdService] Emergency cleanup: deleting ${newlyUploadedUrls.length} orphaned files due to error: $e');
        try {
          await FileService.deleteMultipleFiles(newlyUploadedUrls);
        } catch (cleanupError) {
          debugPrint('[AdService] Failed to cleanup orphaned files: $cleanupError');
        }
      }
      rethrow;
    }
    } finally {
      for (final temp in tempFilesToCleanup) {
        try {
          if (await temp.exists()) await temp.delete();
        } catch (e) {
          debugPrint('[AdService] Failed to delete temp compressed file ${temp.path}: $e');
        }
      }
    }
  }

  /// Get a single ad by ID
  static Future<AdModel?> getAdById(String id) async {
    try {
      final isOffline = await NetworkService.isOffline();
      final doc = await _adsCollection.doc(id).get(
        GetOptions(source: isOffline ? Source.cache : Source.serverAndCache),
      );
      if (doc.exists) {
        return AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }
      return null;
    } catch (e) {
      debugPrint('Error getting ad by ID: $e');
      return null;
    }
  }

  /// Fetch unique viewer records for an ad from `viewLogs` (admin-only by rules)
  static Future<List<AdViewerRecord>> getAdViewers(String adId) async {
    final snap = await _db
        .collection('viewLogs')
        .where('listingId', isEqualTo: adId)
        .get();
    return resolveViewerRecords(snap);
  }

  /// Resolve viewer log documents into enriched [AdViewerRecord] entries
  /// with user profiles and private contacts (admin-only by rules).
  static Future<List<AdViewerRecord>> resolveViewerRecords(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) async {
    final rawLogs = <Map<String, dynamic>>[];
    final userIdsSet = <String>{};

    for (final doc in snap.docs) {
      final data = doc.data();
      final rawUid = data['userId'];
      final String? userId = (rawUid is String && rawUid.trim().isNotEmpty)
          ? rawUid.trim()
          : null;
      if (userId != null) {
        userIdsSet.add(userId);
      }
      final rawViewerId = data['viewerId'];
      final String? viewerId = (rawViewerId is String && rawViewerId.trim().isNotEmpty)
          ? rawViewerId.trim()
          : null;
      final rawTime = data['firstViewedAt'];
      final DateTime? viewedAt = rawTime is Timestamp ? rawTime.toDate() : null;

      rawLogs.add({
        'logId': doc.id,
        'userId': userId,
        'viewerId': viewerId,
        'viewedAt': viewedAt,
      });
    }

    final userIds = userIdsSet.toList();
    final Map<String, Map<String, dynamic>> profilesByUid = {};
    final Map<String, Map<String, dynamic>> contactsByUid = {};

    for (var i = 0; i < userIds.length; i += 10) {
      final end = (i + 10 < userIds.length) ? i + 10 : userIds.length;
      final chunk = userIds.sublist(i, end);
      try {
        final usersSnap = await _db
            .collection('users')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        for (final doc in usersSnap.docs) {
          profilesByUid[doc.id] = doc.data();
        }
      } catch (e) {
        debugPrint('[AdService] getAdViewers batch user fetch failed ($e), falling back per doc');
        await Future.wait(chunk.map((uid) async {
          try {
            final doc = await _db.collection('users').doc(uid).get();
            if (doc.exists && doc.data() != null) {
              profilesByUid[uid] = doc.data()!;
            }
          } catch (_) {}
        }));
      }
    }

    if (userIds.isNotEmpty) {
      await Future.wait(userIds.map((uid) async {
        try {
          final contactSnap = await _db
              .collection('users')
              .doc(uid)
              .collection('private')
              .doc('contact')
              .get();
          if (contactSnap.exists && contactSnap.data() != null) {
            contactsByUid[uid] = contactSnap.data()!;
          }
        } catch (_) {}
      }));
    }

    final records = rawLogs.map((entry) {
      final String? userId = entry['userId'] as String?;
      final bool isGuest = userId == null || userId.isEmpty;
      if (isGuest) {
        return AdViewerRecord(
          logId: entry['logId'] as String,
          userId: null,
          viewerId: entry['viewerId'] as String?,
          accountType: 'guest',
          viewedAt: entry['viewedAt'] as DateTime?,
        );
      }

      final profile = profilesByUid[userId] ?? const <String, dynamic>{};
      final contact = contactsByUid[userId] ?? const <String, dynamic>{};
      final rawName = (profile['name'] ?? profile['displayName'] ?? '').toString().trim();
      final photoUrl = (profile['photoUrl'] ?? '').toString().trim();
      final phone = (contact['phone'] ?? profile['phone'] ?? '').toString().trim();
      final email = (contact['email'] ?? profile['email'] ?? '').toString().trim();
      final accountType = (profile['accountType'] ?? 'user').toString().trim();

      return AdViewerRecord(
        logId: entry['logId'] as String,
        userId: userId,
        viewerId: entry['viewerId'] as String?,
        displayName: rawName,
        photoUrl: photoUrl,
        phone: phone,
        email: email,
        accountType: accountType.isEmpty ? 'user' : accountType,
        viewedAt: entry['viewedAt'] as DateTime?,
      );
    }).toList();

    records.sort((a, b) {
      final aTime = a.viewedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.viewedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });

    return records;
  }


  /// Генерация поисковых токенов для полнотекстового индексирования в Firestore
  static List<String> generateSearchKeywords({
    required String title,
    required String description,
    required String category,
    required String location,
    Map<String, dynamic>? extraFields,
  }) {
    final Set<String> tokens = {};

    // Подгружаем словарь синонимов/транслитерации заранее — не блокируем эту
    // синхронную функцию ожиданием: к моменту, когда пользователь реально
    // публикует объявление (спустя минуты работы с формой), ассет почти
    // наверняка уже загрузился. Если нет — просто нет расширения для ЭТОГО
    // объявления, самоисправляется при следующем сохранении.
    SearchNormalizer.ensureLoaded();

    void extractTokens(String text) {
      if (text.trim().isEmpty) return;
      final clean = text.toLowerCase();
      final words = clean.split(RegExp(r'[^a-z0-9а-яёәғқңөұүһіҗ]+')).where((w) => w.length >= 2);

      for (final word in words) {
        for (final variant in SearchNormalizer.expandWord(word)) {
          tokens.add(variant);
          // Добавляем префиксы от 2 до 10 символов для быстрого поиска на лету
          for (int i = 2; i <= variant.length && i <= 10; i++) {
            tokens.add(variant.substring(0, i));
          }
        }
      }
    }

    extractTokens(title);
    extractTokens(category);
    extractTokens(location);
    if (extraFields != null) {
      for (final entry in extraFields.entries) {
        final v = entry.value?.toString().trim() ?? '';
        if (v.isNotEmpty) extractTokens(v);
      }
    }
    if (description.isNotEmpty) {
      extractTokens(description.length > 250 ? description.substring(0, 250) : description);
    }

    // Расширение через словарь синонимов даёт заметно больше токенов на
    // слово, чем раньше — поднимаем потолок, чтобы описание не обрезалось
    // раньше времени (see search_synonyms.json plan). 200 коротких строк
    // не создаёт риска для лимита размера документа Firestore (1 МиБ).
    return tokens.take(200).toList();
  }

  /// Create a new advertisement in Firestore (supports optional customId)
  static Future<String?> createAd(AdModel ad, {String? customId}) async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      final docRef = customId != null ? _adsCollection.doc(customId) : _adsCollection.doc();
      final mapData = ad.toMap();
      mapData['searchKeywords'] = generateSearchKeywords(
        title: ad.title,
        description: ad.description,
        category: ad.category,
        location: ad.location,
        extraFields: ad.extraFields,
      );
      await docRef.set(mapData);
      return docRef.id;
    } catch (e) {
      debugPrint('Error creating ad: $e');
      return null;
    }
  }

  /// Get all active ads stream (Optimized to NOT require composite indices for now)
  static Stream<List<AdModel>> getActiveAdsStream() {
    return _adsCollection
        .orderBy('timestamp', descending: true)
        .limit(100) // Берем только 100 последних для ленты, чтобы не тормозило
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .where((ad) => ad.active && ad.status == 'active')
            .toList());
  }

  static Future<Map<String, dynamic>> getActiveAdsPaginated({
    DocumentSnapshot? startAfter, 
    int limit = 20,
    String? category,
    String? city,
    String? searchQuery,
    double? minPrice,
    double? maxPrice,
    String? condition,
    String? sortBy,
    bool forceServer = false,
  }) async {
    try {
      // Базовые фильтры статуса — выполняются на стороне Firestore.
      // Для category и city требуются составные индексы:
      //   • status ASC + timestamp DESC
      //   • status ASC + category ASC + timestamp DESC
      //   • status ASC + location ASC + timestamp DESC
      // Их можно создать в Firebase Console → Firestore → Indexes.
      Query query = _adsCollection
          .where('active', isEqualTo: true)
          .where('status', isEqualTo: 'active');

      if (category != null && category != 'Все') {
        query = query.where('category', isEqualTo: category);
      }
      
      if (city != null && city != 'Все') {
        query = query.where('location', isEqualTo: city);
      }

      // condition filter is applied client-side below, after snapshot fetch

      query = query.orderBy('timestamp', descending: sortBy != 'oldest');

      if (startAfter != null) {
        query = query.startAfterDocument(startAfter);
      }

      // Буфер limit*2 нужен только для клиентских фильтров
      // (searchQuery, minPrice, maxPrice, condition), которые пока нельзя
      // выразить составным индексом вместе с другими where.
      final bool hasClientFilters = (searchQuery != null && searchQuery.isNotEmpty) ||
          minPrice != null ||
          maxPrice != null ||
          (condition != null && condition != 'Все');
      final int fetchLimit = hasClientFilters ? limit * 2 : limit;

      final isOffline = await NetworkService.isOffline();
      QuerySnapshot snapshot;
      if (isOffline) {
        snapshot = await query.limit(fetchLimit).get(
          const GetOptions(source: Source.cache),
        );
      } else if (forceServer) {
        try {
          snapshot = await query.limit(fetchLimit).get(
            const GetOptions(source: Source.server),
          ).timeout(const Duration(seconds: 4));
        } catch (e) {
          debugPrint('[AdService] Force server fetch timed out or failed ($e), falling back to serverAndCache');
          snapshot = await query.limit(fetchLimit).get(
            const GetOptions(source: Source.serverAndCache),
          );
        }
      } else {
        snapshot = await query.limit(fetchLimit).get(
          const GetOptions(source: Source.serverAndCache),
        );
      }

      // Храним пары (DocumentSnapshot, AdModel), чтобы при клиентской фильтрации
      // и обрезке до limit вернуть точный курсор lastDocument и не пропускать объявления.
      List<MapEntry<QueryDocumentSnapshot, AdModel>> entries = snapshot.docs
          .map((doc) => MapEntry(doc, AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id)))
          .toList();

      // Клиентские фильтры, которые пока не поддерживаются составным индексом
      if (searchQuery != null && searchQuery.isNotEmpty) {
        entries = entries.where((e) =>
          FuzzyMatcher.isMatch(searchQuery, '${e.value.title} ${e.value.description}')
        ).toList();
      }

      if (minPrice != null) {
        entries = entries.where((e) => e.value.price >= minPrice).toList();
      }

      if (maxPrice != null) {
        entries = entries.where((e) => e.value.price <= maxPrice).toList();
      }

      // ✅ condition filter: client-side to avoid missing Firestore composite index
      if (condition != null && condition != 'Все') {
        entries = entries.where((e) => e.value.condition == condition).toList();
      }

      bool wasTruncated = false;
      if (entries.length > limit) {
        entries = entries.sublist(0, limit);
        wasTruncated = true;
      }

      final List<AdModel> ads = entries.map((e) => e.value).toList();
      final DocumentSnapshot? lastDoc = wasTruncated
          ? entries.last.key
          : (snapshot.docs.isNotEmpty ? snapshot.docs.last : null);
      final bool hasMore = wasTruncated || snapshot.docs.length >= fetchLimit;

      // Сохраняем свежие объявления первой страницы ленты по умолчанию в кэш
      final bool isDefaultHomeFeed = startAfter == null &&
          (category == null || category == 'Все') &&
          (city == null || city == 'Все') &&
          (searchQuery == null || searchQuery.isEmpty) &&
          minPrice == null &&
          maxPrice == null &&
          (condition == null || condition == 'Все') &&
          (sortBy == null || sortBy == 'newest');

      if (isDefaultHomeFeed && ads.isNotEmpty) {
        FeedCacheService.saveFeed(ads);
      }
      
      return {
        'ads': ads,
        'lastDocument': lastDoc,
        'hasMore': hasMore,
        'fromCacheFallback': false,
      };
    } catch (e) {
      debugPrint('Error fetching paginated ads: $e');
      if (startAfter == null) {
        final cached = FeedCacheService.getCachedFeed();
        if (cached != null && cached.isNotEmpty) {
          debugPrint('[AdService] Returning ${cached.length} cached ads on fetch failure fallback.');
          return {
            'ads': cached,
            'lastDocument': null,
            'hasMore': false,
            'fromCacheFallback': true,
          };
        }
      }
      rethrow;
    }
  }


  /// Get ALL ads stream for admin (Active, Pending, Archived, Rejected)
  static Stream<List<AdModel>> getAllAdsStreamAdmin() {
    return _adsCollection
        .orderBy('timestamp', descending: true)
        .limit(300)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .toList());
  }

  /// Get pending ads stream for admin review
  static Stream<List<AdModel>> getPendingAdsStream() {
    return _adsCollection
        .where('status', isEqualTo: 'pending')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .toList());
  }

  /// Get archived or inactive ads stream for admin
  static Stream<List<AdModel>> getArchivedAdsStreamAdmin() {
    return _adsCollection
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
              // FIX: pending-объявления тоже хранятся с active == false — без
              // исключения status == 'pending' они протекали и сюда, дублируя
              // вкладку "На проверке" во вкладке "Архив/Отклонённые".
              .where((ad) => ad.status != 'pending' && (!ad.active || ad.status == 'archived' || ad.status == 'rejected'))
              .toList();
          list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          return list;
        });
  }

  /// Get ads for a specific user
  static Stream<List<AdModel>> getAdsByUserStream(String userId) {
    return _adsCollection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
              .where((ad) => ad.active)
              .toList();
          list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          return list;
        });
  }

  /// Get current user ads (Includes active, pending, and archived ads for proper tabs population)
  static Stream<List<AdModel>> getMyAdsStream() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value([]);
    return _adsCollection
        .where('userId', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
              .toList();
          list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          return list;
        });
  }

  /// Update an existing ad
  static Future<void> updateAd(String adId, Map<String, dynamic> updates) async {
    try {
      // 1. Получаем текущее состояние объявления перед обновлением
      final doc = await _adsCollection.doc(adId).get();
      if (!doc.exists) return;
      final oldAd = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);

      // 2. 🔒 Strip protected keys (views, favorites, userId) for non-admins so Firestore Security Rules pass cleanly
      final String? currentUid = _auth.currentUser?.uid;
      bool isAdmin = false;
      if (currentUid != null) {
        final userData = await UserService.getUserById(currentUid);
        isAdmin = userData?.accountType == 'admin';
      }

      if (!isAdmin) {
        updates.remove('views');
        updates.remove('favorites');
        updates.remove('userId');
      }

      // 🔒 updateAd() has exactly one caller — the edit path in
      // uploadAndPublishAd(), which always submits a freshly-built
      // AdModel.toMap(). That map's 'timestamp' is always
      // FieldValue.serverTimestamp() (correct for NEW ads, wrong for edits —
      // it would bump an edited ad's feed position for free on every save,
      // bypassing the daily posting rate limit entirely since that limit
      // only runs on create). Stripping it here means Firestore leaves the
      // existing value untouched. Only createAd() should ever set timestamp.
      updates.remove('timestamp');

      // 3. Авто-обновление поисковых токенов при изменении текста
      final String title = updates['title'] ?? oldAd.title;
      final String description = updates['description'] ?? oldAd.description;
      final String category = updates['category'] ?? oldAd.category;
      final String location = updates['location'] ?? oldAd.location;

      final Map<String, dynamic>? extraFields = updates['extraFields'] is Map
          ? Map<String, dynamic>.from(updates['extraFields'] as Map)
          : oldAd.extraFields;

      updates['searchKeywords'] = generateSearchKeywords(
        title: title,
        description: description,
        category: category,
        location: location,
        extraFields: extraFields,
      );

      // 4. Выполняем обновление
      await _adsCollection.doc(adId).update(updates);

      // 3. Логика уведомления о снижении цены
      if (updates.containsKey('price')) {
        final double? oldPrice = oldAd.price;
        final double? newPrice = double.tryParse(updates['price'].toString().replaceAll(RegExp(r'[^0-9.]'), ''));

        if (oldPrice != null && newPrice != null && newPrice < oldPrice) {
          updates['oldPrice'] = oldAd.price; // Сохраняем старую цену для красоты в UI
          _notifyPriceDrop(adId, oldAd.title, updates['price'].toString());
        }

      }
    } catch (e) {
      debugPrint('Error updating ad: $e');
      rethrow;
    }
  }

  /// Внутренний метод для поиска "фанатов" товара и отправки уведомлений
  static Future<void> _notifyPriceDrop(String adId, String title, String newPrice) async {
    try {
      // Ищем всех пользователей, у которых этот adId в списке избранного
      final usersSnapshot = await _db.collection('users')
          .where('favoriteIds', arrayContains: adId)
          .get();

      for (var userDoc in usersSnapshot.docs) {
        final userId = userDoc.id;
        // Отправляем уведомление через наш NotificationService
        NotificationService.saveNotificationToFirestore(
          uid: userId,
          title: 'Цена снижена! 🔥',
          body: 'Товар "$title" теперь стоит $newPrice. Самое время забрать его!',
          type: 'price_drop',
          data: {'adId': adId},
        ).catchError((e) {
          debugPrint('[AD_SERVICE] notifyPriceDrop failed for user $userId: $e');
        });
      }
    } catch (e) {
      debugPrint('Error notifying price drop: $e');
    }
  }


  /// Delete an ad and its associated files
  static Future<void> deleteAd(String adId) async {
    try {
      final doc = await _adsCollection.doc(adId).get();
      if (doc.exists) {
        final ad = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
        try {
          if (ad.images.isNotEmpty) await FileService.deleteMultipleFiles(ad.images);
        } catch (e) {
          debugPrint('Error deleting ad images from storage: $e');
        }
        try {
          if (ad.videoUrl != null && ad.videoUrl!.isNotEmpty) await FileService.deleteFile(ad.videoUrl!);
        } catch (e) {
          debugPrint('Error deleting ad video from storage: $e');
        }
      }
      await _adsCollection.doc(adId).delete();
      FeedCacheService.removeAdFromCache(adId);
    } catch (e) {
      debugPrint('Error deleting ad: $e');
      rethrow;
    }
  }

  /// Toggle ad status (active/archived)
  static Future<void> toggleAdStatus(String adId, bool isActive) async {
    try {
      await _adsCollection.doc(adId).update({
        'active': isActive,
        'status': isActive ? 'active' : 'archived',
      });
      if (!isActive) {
        FeedCacheService.removeAdFromCache(adId);
      }
    } catch (e) {
      debugPrint('Error toggling ad status: $e');
      rethrow;
    }
  }

  /// Extend ad duration by 30 days
  static Future<void> extendAd(String adId) async {
    try {
      await _adsCollection.doc(adId).update({
        'active': true,
        'status': 'active',
        'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(days: 30))),
        'notifiedExpiry': false, // Reset notification flag
      });
    } catch (e) {
      debugPrint('Error extending ad: $e');
      rethrow;
    }
  }

  /// Approve an ad (for admin)
  static Future<void> approveAd(String adId) async {
    try {
      final doc = await _adsCollection.doc(adId).get();
      if (!doc.exists) return;
      final ad = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);

      await _adsCollection.doc(adId).update({
        'status': 'active',
        'active': true,
        // Обновляем timestamp публикации на текущий момент, чтобы одобренное
        // объявление встало в самое начало ленты (orderBy timestamp DESC),
        // а не терялось внизу, если модерация заняла время.
        'timestamp': FieldValue.serverTimestamp(),
        // Чистим причину прошлого отклонения — иначе после повторной
        // модерации на карточке объявления всплывал бы устаревший текст.
        'rejectionReason': FieldValue.delete(),
      });

      // Мгновенно обновляем кэш ленты (поднимаем одобренное объявление наверх)
      FeedCacheService.prependOrUpdateAdInCache(
        ad.copyWith(
          status: 'active',
          active: true,
          timestamp: DateTime.now(),
          rejectionReason: null,
        ),
      );

      // Отправляем уведомление владельцу
      NotificationService.saveNotificationToFirestore(
        uid: ad.userId,
        title: 'Объявление одобрено! ✅',
        body: 'Ваше объявление "${ad.title}" прошло модерацию и теперь доступно всем пользователям.',
        type: 'ad_approved',
        data: {'adId': adId},
      ).catchError((e) {
        debugPrint('[AD_SERVICE] approveAd notification failed: $e');
      });
    } catch (e) {
      debugPrint('Error approving ad: $e');
      rethrow;
    }
  }

  /// Reject an ad (for admin) — MYAGKIY (soft) reject: помечаем статусом, ничего
  /// не удаляем. Пользователь может исправить и опубликовать заново через
  /// "Редактировать" (снова идёт полная ИИ-модерация) — на случай, если
  /// модератор ошибся. Симметрично отклонению через Telegram-бота.
  /// my_ads_screen.dart уже корректно обрабатывает status == 'rejected':
  /// отдельный бейдж, без кнопки мгновенной реактивации.
  static Future<void> rejectAd(String adId, {String reason = 'Нарушение правил размещения'}) async {
    try {
      final doc = await _adsCollection.doc(adId).get();
      if (!doc.exists) return;
      final ad = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);

      await _adsCollection.doc(adId).update({
        'status': 'rejected',
        'active': false,
        // Сохраняем на самом объявлении, а не только в уведомлении — иначе
        // владелец мог узнать причину, только вернувшись в колокольчик,
        // вместо того чтобы увидеть её прямо на странице объявления.
        'rejectionReason': reason,
      });

      // Отправляем уведомление об отклонении
      NotificationService.saveNotificationToFirestore(
        uid: ad.userId,
        title: 'Объявление отклонено ❌',
        body: 'Ваше объявление "${ad.title}" было отклонено модератором. Причина: $reason',
        type: 'ad_rejected',
        data: {'adId': adId, 'reason': reason},
      ).catchError((e) {
        debugPrint('[AD_SERVICE] rejectAd notification failed: $e');
      });
    } catch (e) {
      debugPrint('Error rejecting ad: $e');
      rethrow;
    }
  }

  /// Get recommended ads
  static Stream<List<AdModel>> getRecommendationsStream() {
    return _adsCollection
        .where('active', isEqualTo: true)
        .where('status', isEqualTo: 'active')
        .orderBy('timestamp', descending: true)
        .limit(20)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .toList());
  }

  /// === СИСТЕМА ЖИЗНЕННОГО ЦИКЛА ОБЪЯВЛЕНИЙ ===

  /// 1. Проверка и уведомление пользователей об истечении (для юзера)
  static Future<void> checkMyAdsLifecycle() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final now = DateTime.now();
    final threeDaysFromNow = now.add(const Duration(days: 3));

    // Находим активные объявления, которые скоро истекут
    final snapshot = await _adsCollection
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: 'active')
        .where('notifiedExpiry', isEqualTo: false)
        .get();

    for (var doc in snapshot.docs) {
      final ad = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      if (ad.expiresAt != null && ad.expiresAt!.isBefore(threeDaysFromNow)) {
        // Отправляем уведомление
        NotificationService.saveNotificationToFirestore(
          uid: uid,
          title: 'Срок объявления истекает! ⏳',
          body: 'Ваше объявление "${ad.title}" скоро будет перенесено в архив. Продлите его, чтобы не потерять просмотры.',
          type: 'ad_expiring',
          data: {'adId': ad.id},
        ).catchError((e) {
          debugPrint('[AD_SERVICE] Expiry notification failed: $e');
        });
        // Помечаем, что уведомили
        await doc.reference.update({'notifiedExpiry': true});
      }
      
      // Если уже истекло — переносим в архив автоматически
      if (ad.expiresAt != null && ad.expiresAt!.isBefore(now)) {
        await toggleAdStatus(ad.id, false);
      }
    }
  }

  /// 2. Глобальная ежемесячная чистка (запускается админом)
  static Future<void> runGlobalCleanupIfNeeded() async {
    final user = await UserService.getUserById(_auth.currentUser?.uid ?? '');
    if (user?.accountType != 'admin') return;

    final settingsDoc = _db.collection('settings').doc('lifecycle');
    final snap = await settingsDoc.get();
    
    DateTime lastCleanup = DateTime(2024);
    if (snap.exists) {
      lastCleanup = (snap.data()?['lastCleanup'] as Timestamp).toDate();
    }

    // Если прошло больше 30 дней с последней чистки
    if (DateTime.now().difference(lastCleanup).inDays >= 30) {
      debugPrint('[LIFECYCLE] Starting monthly cleanup...');
      
      // Удаляем старые архивные объявления (которым больше 30 дней в архиве)
      int deletedCount = await cleanupOldArchivedAds();
      
      await settingsDoc.set({
        'lastCleanup': FieldValue.serverTimestamp(),
        'lastDeletedCount': deletedCount,
      }, SetOptions(merge: true));
      
      debugPrint('[LIFECYCLE] Cleanup finished. Deleted: $deletedCount');
    }
  }

  /// Search ads by query with native Firestore index search + relevance ranking
  static Future<List<AdModel>> searchAds(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];

    try {
      final isOffline = await NetworkService.isOffline();
      final queryTokens = generateSearchKeywords(
        title: cleanQuery,
        description: '',
        category: '',
        location: '',
      );

      final Map<String, AdModel> candidatesMap = {};

      // 1. Полнотекстовый поиск через GIN-индекс Firestore (arrayContainsAny по токенам)
      if (queryTokens.isNotEmpty) {
        try {
          final indexedSnap = await _adsCollection
              .where('active', isEqualTo: true)
              .where('status', isEqualTo: 'active')
              .where('searchKeywords', arrayContainsAny: queryTokens.take(10).toList())
              .limit(200)
              .get(GetOptions(source: isOffline ? Source.cache : Source.serverAndCache));

          for (var doc in indexedSnap.docs) {
            final ad = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
            candidatesMap[ad.id] = ad;
          }
        } catch (e) {
          debugPrint('[AdService] searchKeywords index query fallback: $e');
        }
      }

      // 2. Фолбэк для неиндексированных старых объявлений или малого количества результатов
      if (candidatesMap.length < 20) {
        final recentSnap = await _adsCollection
            .where('active', isEqualTo: true)
            .where('status', isEqualTo: 'active')
            .orderBy('timestamp', descending: true)
            .limit(200)
            .get(GetOptions(source: isOffline ? Source.cache : Source.serverAndCache));

        for (var doc in recentSnap.docs) {
          final ad = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
          candidatesMap[ad.id] = ad;
        }
      }

      // 3. Отбор совпадений через FuzzyMatcher
      final List<AdModel> results = [];
      for (var ad in candidatesMap.values) {
        final isMatch = FuzzyMatcher.isMatch(cleanQuery, '${ad.title} ${ad.description} ${ad.category} ${ad.location}');
        if (isMatch) {
          results.add(ad);
        }
      }

      // 4. Сеньор-ранжирование по релевантности (Точное совпадение в заголовке > Префикс > Описание)
      final qLower = cleanQuery.toLowerCase();
      results.sort((a, b) {
        final aTitle = a.title.toLowerCase();
        final bTitle = b.title.toLowerCase();

        final aExact = aTitle == qLower;
        final bExact = bTitle == qLower;
        if (aExact && !bExact) return -1;
        if (!aExact && bExact) return 1;

        final aPrefix = aTitle.startsWith(qLower);
        final bPrefix = bTitle.startsWith(qLower);
        if (aPrefix && !bPrefix) return -1;
        if (!aPrefix && bPrefix) return 1;

        final aContains = aTitle.contains(qLower);
        final bContains = bTitle.contains(qLower);
        if (aContains && !bContains) return -1;
        if (!aContains && bContains) return 1;

        return b.timestamp.compareTo(a.timestamp);
      });

      return results;
    } catch (e) {
      debugPrint('Error searching ads: $e');
      return [];
    }
  }

  /// Get similar ads by category
  /// Фильтры active/status применяются на стороне Firestore, а не на клиенте,
  /// чтобы не скачивать всю коллекцию категории целиком.
  /// Составной индекс: category ASC + active ASC + status ASC + timestamp DESC
  static Stream<List<AdModel>> getSimilarAdsStream(String category, String currentAdId) {
    return _adsCollection
        .where('category', isEqualTo: category)
        .where('active', isEqualTo: true)
        .where('status', isEqualTo: 'active')
        .orderBy('timestamp', descending: true)
        .limit(20) // Берём 20 с запасом, чтобы исключить currentAdId и взять 6
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .where((ad) => ad.id != currentAdId)
            .take(6)
            .toList());
  }

  /// Get multiple ads by their IDs
  static Future<List<AdModel>> getAdsByIds(
    List<String> ids, {
    bool throwOnError = false,
  }) async {
    final uniqueIds = <String>[];
    final seen = <String>{};
    for (final rawId in ids) {
      final cleanId = rawId.trim();
      if (cleanId.isNotEmpty && seen.add(cleanId)) {
        uniqueIds.add(cleanId);
      }
    }
    if (uniqueIds.isEmpty) return [];
    try {
      List<AdModel> allAds = [];
      final isOffline = await NetworkService.isOffline();

      for (var i = 0; i < uniqueIds.length; i += 10) {
        final end = (i + 10 < uniqueIds.length) ? i + 10 : uniqueIds.length;
        final chunk = uniqueIds.sublist(i, end);
        final snapshot = await _adsCollection.where(FieldPath.documentId, whereIn: chunk).get(
          GetOptions(source: isOffline ? Source.cache : Source.serverAndCache),
        );
        allAds.addAll(snapshot.docs.map((doc) => AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id)));
      }
      return allAds;
    } catch (e) {
      debugPrint('Error fetching ads by IDs: $e');
      if (throwOnError) rethrow;
      return [];
    }
  }

  /// Clean up old archived ads (older than 90 days) to save space
  static Future<int> cleanupOldArchivedAds() async {
    try {
      final ninetyDaysAgo = DateTime.now().subtract(const Duration(days: 90));
      final snapshot = await _adsCollection
          .where('status', isEqualTo: 'archived')
          .where('timestamp', isLessThan: Timestamp.fromDate(ninetyDaysAgo))
          .get();

      int deletedCount = 0;
      for (var doc in snapshot.docs) {
        await deleteAd(doc.id);
        deletedCount++;
      }
      return deletedCount;
    } catch (e) {
      debugPrint('Error cleaning up archived ads: $e');
      return 0;
    }
  }
  /// Delete all ads by a specific user (for account deletion)
  static Future<void> deleteUserAds(String userId) async {
    try {
      final snapshot = await _adsCollection.where('userId', isEqualTo: userId).get();
      final deleteFutures = snapshot.docs.map((doc) => deleteAd(doc.id));
      await Future.wait(deleteFutures);
      debugPrint('All ads for user $userId deleted ✅');
    } catch (e) {
      debugPrint('Error deleting user ads: $e');
    }
  }

  // ─── MODERATION HELPERS (private, extracted for testability) ──────────────

  /// Парсит строку ответа Gemini → вердикт.
  /// Чистая функция без побочных эффектов — легко тестировать изолированно.
  ///
  /// SECURITY: использует startsWith(), а не contains(), чтобы исключить
  /// prompt injection через текст объявления, который Gemini может эхоировать
  /// в своём ответе (например, "Текст содержит 'APPROVED' в описании").
  static String _parseModerationResult(String result) {
    final trimmed = result.trim();
    final upper  = trimmed.toUpperCase();

    if (upper.startsWith('APPROVED')) return 'APPROVED';

    if (upper.startsWith('REJECTED')) {
      final afterReject = trimmed.substring('REJECTED'.length).trim();
      final reason = afterReject.startsWith(':')
          ? afterReject.substring(1).trim()
          : afterReject;
      return reason.isNotEmpty ? 'REJECTED: $reason' : 'REJECTED';
    }

    if (upper.startsWith('MANUAL_REVIEW')) return 'MANUAL_REVIEW';

    // Нераспознанный / многословный ответ — подозрительно.
    // Может означать prompt injection или нестабильность модели.
    // Не fail-open: MANUAL_REVIEW безопаснее.
    debugPrint('[AdService] Gemini unrecognised verdict (possible injection): "${trimmed.length > 80 ? trimmed.substring(0, 80) : trimmed}" → MANUAL_REVIEW');
    return 'MANUAL_REVIEW';
  }

  /// Классифицирует тип исключения для Analytics / Crashlytics.
  /// Возвращает одну из строк: 'timeout' | 'network' | 'quota' |
  ///   'service_unavailable' | 'auth_error' | 'parse_error' | 'unknown'
  static String _classifyNetworkError(Object e) {
    if (e is TimeoutException) return 'timeout';

    final msg = e.toString().toLowerCase();

    // Квота Gemini API (429 / RESOURCE_EXHAUSTED)
    if (msg.contains('429') ||
        msg.contains('quota') ||
        msg.contains('resource_exhausted') ||
        msg.contains('resourceexhausted')) {
      return 'quota';
    }
    // Сервис недоступен (500 / 503)
    if (msg.contains('503') ||
        msg.contains('502') ||
        msg.contains('500') ||
        msg.contains('service unavailable') ||
        msg.contains('internal server')) {
      return 'service_unavailable';
    }
    // Ошибка аутентификации прокси (401 / 403)
    if (msg.contains('401') ||
        msg.contains('403') ||
        msg.contains('unauthorized') ||
        msg.contains('unauthenticated')) {
      return 'auth_error';
    }
    // Сетевые ошибки (DNS, socket)
    if (msg.contains('socketexception') ||
        msg.contains('network') ||
        msg.contains('connection') ||
        msg.contains('host lookup') ||
        msg.contains('errno')) {
      return 'network';
    }
    // Ошибки парсинга JSON / неожиданный формат ответа
    if (msg.contains('formatexception') ||
        msg.contains('jsondecodeerror') ||
        msg.contains('unexpected character') ||
        msg.contains('invalid json')) {
      return 'parse_error';
    }
    return 'unknown';
  }

  /// Offline-подстраховка: проверяет заголовок + описание на список
  /// стоп-слов из [FallbackModerationKeywords.all].
  ///
  /// Перед сравнением текст нормализуется через [ModerationNormalizer.normalize]:
  ///   - leet-speak (0→о, 1→и, 3→з, 4→ч, 6→б)
  ///   - разделители между буквами ("о-р-у-ж-и-е" → "оружие")
  ///
  /// Возвращает 'MANUAL_REVIEW' при совпадении, иначе 'APPROVED'.
  /// НЕ заменяет ИИ-модерацию — только закрывает worst-case.
  static String _offlineFallbackVerdict(String title, String description) {
    // Нормализуем входной текст: leet + разделители
    final rawText = '$title $description';
    final normalizedText = ModerationNormalizer.normalize(rawText);

    for (final word in FallbackModerationKeywords.all) {
      if (normalizedText.contains(word)) {
        debugPrint(
          '[AdService] Offline stopword match: "$word" '
          '(normalized input: "${normalizedText.length > 60 ? normalizedText.substring(0, 60) : normalizedText}") '
          '→ MANUAL_REVIEW',
        );
        return 'MANUAL_REVIEW';
      }
    }
    return 'APPROVED';
  }
}
