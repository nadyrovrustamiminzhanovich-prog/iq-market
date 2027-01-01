import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/models/ad_viewer_model.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/services/file_service.dart';
import 'package:iqmarket/services/notification_service.dart';
import 'package:iqmarket/services/storage_service.dart';

class DirectoryService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const String _collectionItems = 'directory_items';
  static const String _collectionReviews = 'directory_reviews';
  static const String _collectionViewLogs = 'directory_viewLogs';
  static const String _metaCollection = 'app_config';
  static const String _metaDoc = 'directory_meta';

  static const String _cacheItemsKey = 'cached_directory_items_v1';
  static const String _cacheVersionKey = 'cached_directory_version_v1';
  static const Duration _checkCooldown = Duration(minutes: 5);
  static const Duration _networkTimeout = Duration(seconds: 6);

  static List<DirectoryItemModel>? _memoryCache;
  static int _cachedVersion = -1;
  static DateTime? _lastVersionCheck;
  static Future<List<DirectoryItemModel>>? _inFlightFetch;

  /// Очистить оперативный кэш (например, в тестах или после смены данных)
  static void clearMemoryCache() {
    _memoryCache = null;
    _cachedVersion = -1;
    _lastVersionCheck = null;
    _inFlightFetch = null;
  }

  /// Синхронно возвращает одобренные организации из локального кэша (0 мс)
  /// для мгновенного открытия «Полезное рядом» и работы без интернета.
  static List<DirectoryItemModel> getCachedApprovedItems({
    DirectorySection? section,
    String? city,
  }) {
    final localItems = _readLocalCache();
    if (localItems.isEmpty) return const [];
    return _filterApproved(localItems, section: section, city: city);
  }

  static bool get hasLocalCache => _readLocalCache().isNotEmpty;

  static List<DirectoryItemModel> _readLocalCache() {
    if (_memoryCache != null) return List<DirectoryItemModel>.from(_memoryCache!);
    try {
      final raw = StorageService.getString(_cacheItemsKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(raw);
        _memoryCache = decoded
            .whereType<Map>()
            .map((m) => DirectoryItemModel.fromJsonMap(Map<String, dynamic>.from(m)))
            .toList();
        _cachedVersion = StorageService.getInt(_cacheVersionKey) ?? -1;
        return List<DirectoryItemModel>.from(_memoryCache!);
      }
    } catch (e) {
      debugPrint('[DirectoryService] Error reading local cache: $e');
    }
    return [];
  }

  static Future<void> _writeLocalCache(List<DirectoryItemModel> items, int version) async {
    _memoryCache = List<DirectoryItemModel>.from(items);
    _cachedVersion = version;
    try {
      final serialized = items.map((e) => e.toJsonMap()).toList();
      await StorageService.setString(_cacheItemsKey, jsonEncode(serialized));
      await StorageService.setInt(_cacheVersionKey, version);
    } catch (e) {
      debugPrint('[DirectoryService] Error writing local cache: $e');
    }
  }

  static List<DirectoryItemModel> _filterApproved(
    List<DirectoryItemModel> all, {
    DirectorySection? section,
    String? city,
  }) {
    final normalizedCity = (city == null || city == 'Все') ? null : city;
    final filtered = all.where((item) {
      if (item.status != 'approved') return false;
      if (section != null && item.section != section) return false;
      if (normalizedCity != null && item.city != 'Все' && item.city != normalizedCity) {
        return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      if (a.isVerified != b.isVerified) return a.isVerified ? -1 : 1;
      final ratingCmp = b.ratingAvg.compareTo(a.ratingAvg);
      if (ratingCmp != 0) return ratingCmp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return filtered;
  }

  static Future<List<DirectoryItemModel>> _fetchAllFromServer(
    List<DirectoryItemModel> localItems, {
    required bool forceRefresh,
  }) {
    if (!forceRefresh && _inFlightFetch != null) {
      return _inFlightFetch!;
    }
    final future = () async {
      try {
        final metaSnap = await _db
            .collection(_metaCollection)
            .doc(_metaDoc)
            .get()
            .timeout(_networkTimeout);
        final int serverVersion = (metaSnap.data()?['version'] is num)
            ? (metaSnap.data()!['version'] as num).toInt()
            : 0;
        _lastVersionCheck = DateTime.now();

        if (!forceRefresh &&
            localItems.isNotEmpty &&
            _cachedVersion >= 0 &&
            _cachedVersion == serverVersion) {
          return localItems;
        }

        final snap = await _db
            .collection(_collectionItems)
            .where('status', isEqualTo: 'approved')
            .limit(300)
            .get()
            .timeout(_networkTimeout);

        final fresh = snap.docs
            .map((doc) => DirectoryItemModel.fromMap(doc.data(), doc.id))
            .toList();

        await _writeLocalCache(fresh, serverVersion);
        return fresh;
      } catch (e) {
        debugPrint('[DirectoryService] Fetch error, falling back to cache: $e');
        if (localItems.isNotEmpty) {
          return localItems;
        }
        rethrow;
      }
    }();
    if (!forceRefresh) {
      _inFlightFetch = future;
      future.whenComplete(() {
        if (identical(_inFlightFetch, future)) {
          _inFlightFetch = null;
        }
      });
    }
    return future;
  }

  /// Получение одобренных записей справочника с Version-Stamped Cache.
  /// - В пределах 5 минут после последней проверки: 0 чтений Firestore.
  /// - При проверке: 1 чтение `app_config/directory_meta`. Если версия не менялась,
  ///   весь список отдаётся из SharedPreferences (0 чтений коллекции).
  /// - При медленном/отсутствующем интернете: таймаут 6 с и фоллбэк на локальный кэш.
  static Future<List<DirectoryItemModel>> getApprovedItems({
    DirectorySection? section,
    String? city,
    bool forceRefresh = false,
  }) async {
    final localItems = _readLocalCache();

    if (!forceRefresh &&
        _lastVersionCheck != null &&
        DateTime.now().difference(_lastVersionCheck!) < _checkCooldown &&
        localItems.isNotEmpty) {
      return _filterApproved(localItems, section: section, city: city);
    }

    final all = await _fetchAllFromServer(
      localItems,
      forceRefresh: forceRefresh,
    );
    return _filterApproved(all, section: section, city: city);
  }

  /// Поиск карточки справочника по ID (сначала в локальном кэше, затем в Firestore).
  static Future<DirectoryItemModel?> getItemById(
    String id, {
    bool forceServer = false,
  }) async {
    if (id.isEmpty) return null;
    if (!forceServer) {
      final cached = _readLocalCache();
      for (final item in cached) {
        if (item.id == id) return item;
      }
    }
    try {
      final doc = await _db.collection(_collectionItems).doc(id).get();
      if (!doc.exists || doc.data() == null) return null;
      return DirectoryItemModel.fromMap(doc.data()!, doc.id);
    } catch (e) {
      debugPrint('[DirectoryService] getItemById error: $e');
      return null;
    }
  }

  /// Сжатие и загрузка фото для Справочника в Firebase Storage (`directory/{uid}/...`).
  /// Применяет двухпроходное JPEG-сжатие, чтобы экономить место/трафик без заметной потери качества
  /// и сохранять совместимость с отправкой в Telegram (`sendMediaGroup`).
  static Future<String?> uploadDirectoryPhoto(
    File file,
    String uid, {
    bool isMenuPhoto = false,
  }) async {
    File target = file;
    try {
      target = await FileService.compressForPreset(
        file,
        isMenuPhoto
            ? ImageCompressionPreset.directoryMenu
            : ImageCompressionPreset.directoryPhoto,
      );
      final folder = isMenuPhoto ? 'directory/$uid/menu' : 'directory/$uid';
      return await FileService.uploadFile(target, folder);
    } catch (e) {
      debugPrint('[DirectoryService] uploadDirectoryPhoto error: $e');
      return null;
    } finally {
      await FileService.deleteTempFileIfDifferent(target, file);
    }
  }

  /// Создание заявки пользователем (`pending`) или публикация админом (`approved`).
  static Future<String> submitItem(
    DirectoryItemModel item, {
    required bool isAdmin,
  }) async {
    final docRef = _db.collection(_collectionItems).doc();
    final DirectoryItemModel sanitized = isAdmin
        ? item.copyWith(
            id: docRef.id,
            status: 'approved',
            rejectionReason: '',
            isVerified: true,
          )
        : item.copyWith(
            id: docRef.id,
            status: 'pending',
            rejectionReason: '',
            isVerified: false,
            ratingAvg: 0.0,
            reviewsCount: 0,
            ratingSum: 0,
            views: 0,
          );

    await docRef.set(sanitized.toFirestoreMap(useServerTimestamps: true));

    if (isAdmin) {
      await _bumpDirectoryVersion();
      if (_memoryCache != null) {
        _memoryCache!.insert(0, sanitized);
        await _writeLocalCache(_memoryCache!, _cachedVersion + 1);
      }
    }
    return docRef.id;
  }

  static Future<void> updateItemByAdmin(DirectoryItemModel item) async {
    await _db
        .collection(_collectionItems)
        .doc(item.id)
        .update(item.toFirestoreMap(useServerTimestamps: true)
          ..remove('createdAt')
          ..remove('views'));
    await _bumpDirectoryVersion();
    _updateMemoryItem(item);
  }

  /// Обновление карточки владельцем (уходит на повторную премодерацию `pending`,
  /// рейтинг и верификация сохраняются).
  static Future<void> updateItemByOwner(DirectoryItemModel item) async {
    final sanitized = item.copyWith(
      status: 'pending',
      rejectionReason: '',
    );
    await _db
        .collection(_collectionItems)
        .doc(item.id)
        .update(sanitized.toFirestoreMap(useServerTimestamps: true)
          ..remove('createdAt')
          ..remove('views'));
    if (_memoryCache != null) {
      _memoryCache!.removeWhere((e) => e.id == item.id);
    }
  }

  /// Передача управления карточкой новому владельцу из Админ-панели.
  /// Автоматически включает чат (для не-экстренных разделов) и отправляет
  /// уведомление новому владельцу.
  static Future<void> transferOwnership({
    required DirectoryItemModel item,
    required String newOwnerUid,
    required String newOwnerName,
  }) async {
    await _db.collection(_collectionItems).doc(item.id).update({
      'authorId': newOwnerUid,
      'authorName': newOwnerName,
      'allowChat': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _bumpDirectoryVersion();

    final updated = item.copyWith(
      authorId: newOwnerUid,
      authorName: newOwnerName,
      allowChat: true,
      updatedAt: DateTime.now(),
    );
    _updateMemoryItem(updated);

    if (newOwnerUid.isNotEmpty && newOwnerUid != 'system') {
      await _notifyUser(
        uid: newOwnerUid,
        title: 'Вам передано управление карточкой! 🎉',
        body:
            '«${item.title}» теперь ваша: можно менять меню/данные и отвечать клиентам в чате.',
        type: 'directory_transferred',
        itemId: item.id,
      );
    }
  }

  /// Сообщение об ошибке или жалоба на карточку справочника — попадает в `reports`,
  /// в Админ-панель («Жалобы») и в Telegram админу через `onNewReport`.
  static Future<void> reportItemError({
    required DirectoryItemModel item,
    required String reporterUid,
    required String reason,
    String comment = '',
    bool isComplaint = false,
  }) async {
    await _db.collection('reports').add({
      'targetType': 'directory',
      'reportKind': isComplaint ? 'complaint' : 'error',
      'directoryItemId': item.id,
      'adId': 'dir_${item.id}',
      'adTitle': '[Справочник] ${item.title}',
      'reportedUserId': item.authorId,
      'reportedUserName': item.title,
      'reporterUserId': reporterUid,
      'type': reason,
      'comment': comment.trim(),
      'timestamp': FieldValue.serverTimestamp(),
      'isRead': false,
      'status': 'open',
    });
  }

  /// Получение избранных карточек справочника (сначала из кэша, недостающие — по ID).
  static Future<List<DirectoryItemModel>> getItemsByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final Map<String, DirectoryItemModel> byId = {};

    try {
      final approved = await getApprovedItems();
      for (final item in approved) {
        byId[item.id] = item;
      }
    } catch (_) {}

    final List<DirectoryItemModel> result = [];
    for (final id in ids) {
      final cached = byId[id];
      if (cached != null) {
        result.add(cached);
        continue;
      }
      final fetched = await getItemById(id);
      if (fetched != null) {
        result.add(fetched);
      }
    }
    return result;
  }

  static Future<void> approveItem(DirectoryItemModel item) async {
    await _db.collection(_collectionItems).doc(item.id).update({
      'status': 'approved',
      'rejectionReason': '',
      'isVerified': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _bumpDirectoryVersion();

    final updated = item.copyWith(
      status: 'approved',
      rejectionReason: '',
      isVerified: true,
      updatedAt: DateTime.now(),
    );
    _updateMemoryItem(updated);

    if (item.authorId.isNotEmpty && item.authorId != 'system') {
      await _notifyUser(
        uid: item.authorId,
        title: 'Заявка в Справочник одобрена! ✅',
        body: '«${item.title}» теперь доступно в разделе «${item.section.flatTitle('Русский')}».',
        type: 'directory_approved',
        itemId: item.id,
      );
    }
  }

  static Future<void> rejectItem(DirectoryItemModel item, String reason) async {
    final cleanReason = reason.trim().isEmpty ? 'Не соответствует требованиям справочника' : reason.trim();
    await _db.collection(_collectionItems).doc(item.id).update({
      'status': 'rejected',
      'rejectionReason': cleanReason,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _bumpDirectoryVersion();

    if (_memoryCache != null) {
      _memoryCache!.removeWhere((e) => e.id == item.id);
    }

    if (item.authorId.isNotEmpty && item.authorId != 'system') {
      await _notifyUser(
        uid: item.authorId,
        title: 'Заявка в Справочник отклонена',
        body: '«${item.title}» не прошло модерацию. Причина: $cleanReason',
        type: 'directory_rejected',
        itemId: item.id,
      );
    }
  }

  static Future<void> deleteItem(String itemId) async {
    await _db.collection(_collectionItems).doc(itemId).delete();
    await _bumpDirectoryVersion();
    if (_memoryCache != null) {
      _memoryCache!.removeWhere((e) => e.id == itemId);
      await _writeLocalCache(_memoryCache!, _cachedVersion + 1);
    }
  }

  static Future<List<DirectoryItemModel>> getUserSubmissions(String uid) async {
    final snap = await _db
        .collection(_collectionItems)
        .where('authorId', isEqualTo: uid)
        .limit(50)
        .get();
    final list = snap.docs
        .map((doc) => DirectoryItemModel.fromMap(doc.data(), doc.id))
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  static Future<List<DirectoryItemModel>> getAdminItems({String? status}) async {
    Query<Map<String, dynamic>> query = _db.collection(_collectionItems);
    if (status != null) {
      query = query.where('status', isEqualTo: status);
    }
    final snap = await query.limit(200).get();
    final list = snap.docs
        .map((doc) => DirectoryItemModel.fromMap(doc.data(), doc.id))
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// Получение списка уникальных просмотров карточки справочника (только для админа).
  static Future<List<AdViewerRecord>> getItemViewers(String itemId) async {
    final snap = await _db
        .collection(_collectionViewLogs)
        .where('itemId', isEqualTo: itemId)
        .get();
    return AdService.resolveViewerRecords(snap);
  }

  /// Обновить счётчик просмотров в локальном кэше без бампа версии справочника.
  static void updateCachedViews(String itemId, int views) {
    if (_memoryCache == null) return;
    final idx = _memoryCache!.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    final existing = _memoryCache![idx];
    if (views <= existing.views) return;
    _memoryCache![idx] = existing.copyWith(views: views);
    StorageService.setString(
      _cacheItemsKey,
      jsonEncode(_memoryCache!.map((e) => e.toJsonMap()).toList()),
    );
  }

  /// Получить закэшированное количество просмотров карточки (если есть в памяти).
  static int? getCachedViews(String itemId) {
    if (_memoryCache == null) return null;
    for (final item in _memoryCache!) {
      if (item.id == itemId) return item.views;
    }
    return null;
  }

  static Future<int> getPendingCount() async {
    try {
      final agg = await _db
          .collection(_collectionItems)
          .where('status', isEqualTo: 'pending')
          .count()
          .get();
      return agg.count ?? 0;
    } catch (e) {
      debugPrint('[DirectoryService] getPendingCount error: $e');
      return 0;
    }
  }

  /// Ленивая загрузка отзывов только при открытии вкладки «Отзывы»
  static Future<List<DirectoryReviewModel>> getReviews(
    String itemId, {
    int limit = 25,
  }) async {
    final snap = await _db
        .collection(_collectionReviews)
        .where('itemId', isEqualTo: itemId)
        .limit(limit)
        .get();
    final reviews = snap.docs
        .map((doc) => DirectoryReviewModel.fromMap(doc.data(), doc.id))
        .toList();
    reviews.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return reviews;
  }

  /// Загрузка фото к отзыву (до 3 фото, двухпроходное JPEG-сжатие).
  static Future<String?> uploadReviewPhoto(File file, String uid) async {
    File target = file;
    try {
      target = await FileService.compressForPreset(
        file,
        ImageCompressionPreset.reviewPhoto,
      );
      return await FileService.uploadFile(target, 'directory/$uid/reviews');
    } catch (e) {
      debugPrint('[DirectoryService] uploadReviewPhoto error: $e');
      return null;
    } finally {
      await FileService.deleteTempFileIfDifferent(target, file);
    }
  }

  /// Оставить или обновить свой отзыв (1 пользователь = 1 отзыв на карточку).
  static Future<DirectoryItemModel> submitReview({
    required DirectoryItemModel item,
    required String userId,
    required String userName,
    required int rating,
    required String comment,
    List<String> photos = const [],
  }) async {
    final reviewId = '${userId}_${item.id}';
    final reviewRef = _db.collection(_collectionReviews).doc(reviewId);
    final itemRef = _db.collection(_collectionItems).doc(item.id);
    final sanitizedPhotos = photos
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .take(3)
        .toList();

    late DirectoryItemModel updatedItem;

    await _db.runTransaction((tx) async {
      final existingReviewSnap = await tx.get(reviewRef);
      final itemSnap = await tx.get(itemRef);
      if (!itemSnap.exists) {
        throw Exception('Карточка не найдена');
      }

      final itemData = itemSnap.data()!;
      int currentSum = (itemData['ratingSum'] is num) ? (itemData['ratingSum'] as num).toInt() : 0;
      int currentCount = (itemData['reviewsCount'] is num) ? (itemData['reviewsCount'] as num).toInt() : 0;

      if (existingReviewSnap.exists) {
        final oldRating = (existingReviewSnap.data()?['rating'] is num)
            ? (existingReviewSnap.data()!['rating'] as num).toInt()
            : rating;
        currentSum = (currentSum - oldRating + rating).clamp(0, 1000000);
        tx.update(reviewRef, {
          'rating': rating,
          'comment': comment.trim(),
          'photos': sanitizedPhotos,
          'userName': userName,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        currentSum += rating;
        currentCount += 1;
        tx.set(reviewRef, {
          'itemId': item.id,
          'userId': userId,
          'userName': userName,
          'rating': rating,
          'comment': comment.trim(),
          'photos': sanitizedPhotos,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      final double newAvg = currentCount > 0
          ? double.parse((currentSum / currentCount).toStringAsFixed(2))
          : 0.0;

      tx.update(itemRef, {
        'ratingSum': currentSum,
        'reviewsCount': currentCount,
        'ratingAvg': newAvg,
      });

      updatedItem = item.copyWith(
        ratingSum: currentSum,
        reviewsCount: currentCount,
        ratingAvg: newAvg,
      );
    });

    _updateMemoryItem(updatedItem);
    return updatedItem;
  }

  /// Ответ владельца заведения (или администратора) на отзыв пользователя.
  static Future<DirectoryReviewModel> replyToReview({
    required DirectoryItemModel item,
    required DirectoryReviewModel review,
    required String replyText,
    required String authorName,
  }) async {
    final cleanedReply = replyText.trim();
    final cleanedAuthor =
        authorName.trim().isNotEmpty ? authorName.trim() : item.title;
    final now = DateTime.now();

    await _db.collection(_collectionReviews).doc(review.id).update({
      'ownerReply': cleanedReply,
      'ownerReplyAt': FieldValue.serverTimestamp(),
      'ownerReplyAuthorName': cleanedAuthor,
    });

    if (review.userId.isNotEmpty && review.userId != item.authorId) {
      await _notifyUser(
        uid: review.userId,
        title: 'Ответ от «${item.title}»',
        body: cleanedReply,
        type: 'directory_review_reply',
        itemId: item.id,
      );
    }

    return review.copyWith(
      ownerReply: cleanedReply,
      ownerReplyAt: now,
      ownerReplyAuthorName: cleanedAuthor,
    );
  }

  static Future<void> deleteReview(DirectoryReviewModel review) async {
    final reviewRef = _db.collection(_collectionReviews).doc(review.id);
    final itemRef = _db.collection(_collectionItems).doc(review.itemId);

    await _db.runTransaction((tx) async {
      final reviewSnap = await tx.get(reviewRef);
      final itemSnap = await tx.get(itemRef);
      if (!reviewSnap.exists) return;

      tx.delete(reviewRef);

      if (itemSnap.exists) {
        final itemData = itemSnap.data()!;
        final int oldRating = (reviewSnap.data()?['rating'] is num)
            ? (reviewSnap.data()!['rating'] as num).toInt()
            : review.rating;
        final int currentSum = (itemData['ratingSum'] is num)
            ? (itemData['ratingSum'] as num).toInt()
            : 0;
        final int currentCount = (itemData['reviewsCount'] is num)
            ? (itemData['reviewsCount'] as num).toInt()
            : 0;

        final int newCount = (currentCount - 1).clamp(0, 1000000);
        final int newSum = newCount == 0 ? 0 : (currentSum - oldRating).clamp(0, 1000000);
        final double newAvg = newCount > 0
            ? double.parse((newSum / newCount).toStringAsFixed(2))
            : 0.0;

        tx.update(itemRef, {
          'ratingSum': newSum,
          'reviewsCount': newCount,
          'ratingAvg': newAvg,
        });
      }
    });
  }

  static Future<void> _bumpDirectoryVersion() async {
    _lastVersionCheck = null;
    try {
      await _db.collection(_metaCollection).doc(_metaDoc).set({
        'version': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[DirectoryService] _bumpDirectoryVersion error: $e');
    }
  }

  static void _updateMemoryItem(DirectoryItemModel updated) {
    if (_memoryCache == null) return;
    final idx = _memoryCache!.indexWhere((e) => e.id == updated.id);
    if (updated.status == 'approved') {
      if (idx >= 0) {
        _memoryCache![idx] = updated;
      } else {
        _memoryCache!.insert(0, updated);
      }
    } else if (idx >= 0) {
      _memoryCache!.removeAt(idx);
    }
    StorageService.setString(
      _cacheItemsKey,
      jsonEncode(_memoryCache!.map((e) => e.toJsonMap()).toList()),
    );
  }

  static Future<void> _notifyUser({
    required String uid,
    required String title,
    required String body,
    required String type,
    required String itemId,
  }) async {
    try {
      await NotificationService.saveNotificationToFirestore(
        uid: uid,
        title: title,
        body: body,
        type: type,
        data: {'directoryItemId': itemId},
      );
    } catch (e) {
      debugPrint('[DirectoryService] Cloud notif failed, falling back to direct write: $e');
      try {
        await _db.collection('users').doc(uid).collection('notifications').add({
          'title': title,
          'body': body,
          'type': type,
          'isRead': false,
          'timestamp': FieldValue.serverTimestamp(),
          'data': {'directoryItemId': itemId},
        });
      } catch (inner) {
        debugPrint('[DirectoryService] Direct notif write failed: $inner');
      }
    }
  }
}
