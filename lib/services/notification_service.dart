import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:iqmarket/models/notification_model.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/chat_service.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/services/analytics_service.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/screens/chat_screen.dart';
import 'package:iqmarket/screens/taxi/taxi_service_screen.dart';
import 'package:iqmarket/screens/product_details_screen.dart';
import 'package:iqmarket/screens/notifications_screen.dart';
import 'package:iqmarket/screens/admin/admin_users_screen.dart';
import 'package:iqmarket/widgets/taxi/taxi_coming_soon_dialog.dart';

class NotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final Set<String> _processedMessageIds = {};
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  // P1: Stores notification data from terminated-state launch.
  // Consumed once by [handlePendingNavigation] after the first route is built.
  static Map<String, dynamic>? _pendingNavigationData;

  static Future<void> init() async {
    // 1. Request permissions
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      debugPrint('User granted notification permission ✅');
    }

    // 2. Initialize local notifications
    const AndroidInitializationSettings androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosInit = DarwinInitializationSettings();
    const InitializationSettings initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );
    
    await _notificationsPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.payload != null) {
          debugPrint('Notification payload received: ${response.payload}');
          try {
            final Map<String, dynamic> data = Map<String, dynamic>.from(
              Uri.splitQueryString(response.payload!)
            );
            AnalyticsService.logPushNavigation('push_tapped', extra: {
              'source': 'local_notification',
              'chat_id': data['chatId'] ?? '',
              'sender_id': data['senderId'] ?? ''
            });
            _navigateToChat(data);
          } catch (e, stack) {
            debugPrint('Error parsing notification payload: $e');
            FirebaseCrashlytics.instance.recordError(
              e,
              stack,
              reason: 'Error parsing local notification payload',
              information: ['payload: ${response.payload}'],
            );
          }
        }
      },
    );

    // 3. Setup message handling
    FirebaseMessaging.onMessage.listen((message) => _onForegroundMessage(message));

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('Notification opened from background: ${message.notification?.title}');
      AnalyticsService.logPushNavigation('push_tapped', extra: {
        'source': 'background_tap',
        'chat_id': message.data['chatId'] ?? '',
        'sender_id': message.data['senderId'] ?? ''
      });
      _navigateToChat(message.data);
    });

    // P1 FIX: When app is fully terminated and opened via notification tap,
    // navigatorKey.currentState is null at this point (widget tree not yet built).
    // We store the data and let handlePendingNavigation() consume it after
    // the first route is mounted (called from IQMarketHome.initState).
    final RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('[FCM] Terminated-state launch detected');
      AnalyticsService.logPushNavigation('push_tapped', extra: {
        'source': 'terminated_tap',
        'chat_id': initialMessage.data['chatId'] ?? '',
        'sender_id': initialMessage.data['senderId'] ?? ''
      });
      if (navigatorKey.currentState != null) {
        debugPrint('[FCM] Navigator is ready, navigating directly');
        _navigateToChat(initialMessage.data);
      } else {
        debugPrint('[FCM] Navigator is null, storing pending nav data');
        _pendingNavigationData = initialMessage.data;
      }
    }

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    
    // 4. Token management
    _setupTokenSync();
  }

  static void _setupTokenSync() async {
    String? token = await _messaging.getToken();
    if (token != null) _saveTokenToFirestore(token);

    _messaging.onTokenRefresh.listen((newToken) => _saveTokenToFirestore(newToken));

    // init() отрабатывает один раз на старте приложения (splash_screen), когда
    // пользователь может быть ещё не залогинен: тогда _saveTokenToFirestore
    // выходил по uid == null, и вошедший позже аккаунт оставался вообще без
    // fcmToken до следующего запуска приложения — пуши ему не приходили.
    // Слушаем вход/выход и синхронизируем токен под актуальный uid.
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) return;
      syncTokenForCurrentUser();
    });
  }

  /// Привязать текущий FCM-токен устройства к вошедшему пользователю.
  /// Вызывается при старте, при обновлении токена и на каждый вход.
  static Future<void> syncTokenForCurrentUser() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) await _saveTokenToFirestore(token);
    } catch (e) {
      debugPrint('[NotificationService] syncTokenForCurrentUser error: $e');
    }
  }

  /// Отвязать устройство от аккаунта при выходе.
  ///
  /// Без этого `users/{uid}.fcmToken` навсегда оставался равен токену этого
  /// устройства: сервер продолжал слать сюда пуши вышедшего аккаунта (включая
  /// тексты его чужих переписок), а обработчики пушей писали в Firestore
  /// статусы доставки/прочтения от имени того, кто вошёл позже. Именно так
  /// отправитель получал «2 синие галочки» на свои же сообщения.
  ///
  /// Вызывать ДО FirebaseAuth.signOut() — после выхода прав на запись в
  /// users/{uid} уже не будет.
  static Future<void> clearTokenOnSignOut() async {
    // Таймауты обязательны: обе операции сетевые, а стоят они на пути выхода
    // из аккаунта. Без ограничения по времени офлайн-пользователь не смог бы
    // выйти вообще — Firestore `update()` резолвится только после ответа
    // сервера. Не удалить токен неприятно, заблокировать выход — хуже.
    const timeout = Duration(seconds: 5);
    final uid = UserService.currentUid;
    try {
      if (uid != null) {
        await _db.collection('users').doc(uid).update({
          'fcmToken': FieldValue.delete(),
        }).timeout(timeout);
      }
    } catch (e) {
      debugPrint('[NotificationService] clearTokenOnSignOut Firestore error: $e');
    }
    try {
      // Токен устройства тоже сбрасываем: старый мог остаться закешированным
      // на сервере FCM у прежнего аккаунта. Новый выдастся при следующем
      // getToken() (вход → authStateChanges → syncTokenForCurrentUser).
      await _messaging.deleteToken().timeout(timeout);
    } catch (e) {
      debugPrint('[NotificationService] deleteToken error: $e');
    }
  }

  static Future<void> _saveTokenToFirestore(String token) async {
    final uid = UserService.currentUid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).set({
      'fcmToken': token,
      'lastTokenUpdate': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    debugPrint('FCM Token synced to Firestore ✅');
  }

  /// Адресован ли пуш тому, кто сейчас вошёл на этом устройстве.
  ///
  /// `receiverId` кладёт сервер (functions/index.js: onNewMessage /
  /// onNewNotification). Старые пуши без этого поля считаем своими — иначе
  /// после деплоя клиента до деплоя функций пропали бы все уведомления.
  static bool _isPushForCurrentUser(RemoteMessage message) {
    final receiverId = message.data['receiverId'];
    if (receiverId == null || receiverId.toString().isEmpty) return true;
    final uid = UserService.currentUid;
    // Сессии нет — судить не о чем, обработка всё равно упрётся в правила.
    if (uid == null) return true;
    return receiverId == uid;
  }

  static Future<void> _handleDataMessage(RemoteMessage message) async {
    if (message.messageId != null) {
      if (_processedMessageIds.contains(message.messageId)) return;
      _processedMessageIds.add(message.messageId!);
      if (_processedMessageIds.length > 100) _processedMessageIds.remove(_processedMessageIds.first);
    }

    // Don't show local notification if user is already in this chat
    final incomingChatId = message.data['chatId'];
    final senderId = message.data['senderId'];
    // Свой же пуш (senderId == я) означает, что уведомление адресовано не мне,
    // а просто прилетело на это устройство. Обрабатывать его как «получатель
    // онлайн» нельзя: статусы уйдут на мои собственные сообщения.
    final isOwnEcho = senderId != null && senderId == UserService.currentUid;
    if (incomingChatId != null && incomingChatId == ChatService.activeChatId) {
      // ✅ Пользователь в чате → прочитано (2 синие галочки)
      if (senderId != null && !isOwnEcho) ChatService.markAsRead(senderId);
      return;
    }

    // ✅ WhatsApp-style: пользователь онлайн, получил уведомление, но не в чате
    // → ставим "доставлено" (2 серые галочки)
    if (incomingChatId != null && senderId != null && !isOwnEcho) {
      ChatService.markAsDelivered(senderId, incomingChatId);
    }


    // ✅ NOTE: We do NOT call saveNotificationToFirestore here.
    // Notifications are already saved to Firestore at the time of sending
    // (via ChatService.sendMessage, ChatService.sendOffer, etc.).
    // Calling it here again would cause duplicate notifications.
    // This handler only needs to:
    //   1. Show local system notification (handled in _onForegroundMessage)
    //   2. Process special storage flags below

    if (message.data['type'] == 'driver_verified') {
      await StorageService.setBool('taxi_verified', true);
      await StorageService.setString('taxi_verif_status', 'approved');
    }
    if (message.data['type'] == 'user_verified') {
      await StorageService.setBool('is_verified', true);
    }
  }

  static void _navigateToChat(Map<String, dynamic> data) {
    // Тап по пушу чужого аккаунта (устройство, где он раньше логинился) не
    // должен никуда вести: чат по чужому chatId всё равно закрыт правилами,
    // пользователь получил бы экран «не тот аккаунт».
    final receiverId = data['receiverId'];
    final currentUid = UserService.currentUid;
    if (receiverId != null &&
        receiverId.toString().isNotEmpty &&
        currentUid != null &&
        receiverId != currentUid) {
      debugPrint('[FCM] Навигация отменена: пуш адресован другому аккаунту');
      return;
    }

    final String type = data['type'] ?? '';
    if (type == 'taxi_bid' || type == 'taxi_bid_accepted') {
      // 🔒 Такси-модуль временно закрыт для обычных пользователей (см. home_screen.dart
      // _navToTaxi — вход туда только у админа, у остальных TaxiComingSoonDialog).
      // Без этой проверки старое/админское уведомление могло провести обычного
      // пользователя мимо этого гейта прямо в живой такси-модуль.
      final isAdmin = StorageService.getString('account_type') == 'admin';
      final context = navigatorKey.currentContext;
      if (!isAdmin) {
        debugPrint('Ignoring taxi notification navigation for non-admin user (type: $type)');
        if (context != null) {
          final lang = StorageService.getString('app_lang') ?? 'Русский';
          TaxiComingSoonDialog.show(context, lang: lang);
        }
        return;
      }
      debugPrint('Navigating to TaxiServiceScreen from notification type: $type');
      navigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => const TaxiServiceScreen(lang: 'ru')),
      );
      return;
    }

    if (type == 'new_user') {
      final isAdmin = StorageService.getString('account_type') == 'admin';
      if (isAdmin && navigatorKey.currentState != null) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const AdminUsersScreen()),
        );
      }
      return;
    }

    if (type == 'review') {
      final adId = data['adId'];
      if (adId != null && adId.isNotEmpty) {
        AdService.getAdById(adId).then((ad) {
          if (ad != null && navigatorKey.currentState != null) {
            navigatorKey.currentState?.push(
              MaterialPageRoute(builder: (_) => ProductDetailsScreen(ad: ad, onReport: (_){}, lang: 'ru')),
            );
          }
        });
      }
      return;
    }


    final adId = data['adId'] ?? '';
    final adTitle = data['adTitle'] ?? 'Объявление';
    final adImage = data['adImage'] ?? '';
    final senderId = data['senderId'] ?? '';
    final senderName = data['senderName'] ?? 'Пользователь';
    final senderPhone = data['senderPhone'] ?? '';
    final chatId = data['chatId'] ?? '';

    debugPrint('Navigating to chat with senderId: $senderId, adId: $adId, chatId: $chatId');

    if (senderId.isEmpty) {
      // Раньше здесь был молчаливый return — тап по уведомлению не открывал
      // НИЧЕГО (ни тип 'chat' без senderId, ни любой нераспознанный тип
      // вроде ad_archived/ad_expiring/taxi_bid_rejected, у которых нет полей
      // для чата). Пользователю казалось, что уведомление "не туда кидает".
      // Фолбэк: открываем список уведомлений — там тап по конкретной
      // карточке уже умеет вести куда нужно (notifications_screen.dart).
      debugPrint('Warning: senderId is empty, falling back to NotificationsScreen (type: $type)');
      if (navigatorKey.currentState == null) {
        debugPrint('Error: NavigatorKey state is null, cannot show fallback either');
        return;
      }
      final fallbackLang = StorageService.getString('app_lang') ?? 'Русский';
      navigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => NotificationsScreen(lang: fallbackLang)),
      );
      return;
    }

    final ad = AdModel(
      id: adId,
      title: adTitle,
      description: '',
      price: 0.0,
      category: '',
      images: adImage.isNotEmpty ? [adImage] : [],
      userId: senderId,
      userName: senderName,
      userEmail: '',
      userPhone: senderPhone.isNotEmpty ? senderPhone : null,
      timestamp: DateTime.now(),
      location: '',
    );

    if (navigatorKey.currentState == null) {
      debugPrint('Error: NavigatorKey state is null');
      return;
    }

    navigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => ChatScreen(ad: ad, chatId: chatId.isNotEmpty ? chatId : null)),
    );
  }

  static Future<void> saveNotificationToFirestore({
    required String title,
    required String body,
    String type = 'system',
    Map<String, dynamic>? data,
    String? uid, // Добавили опциональный UID
  }) async {
    if (kDebugMode && Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    final targetUid = uid ?? UserService.currentUid;
    try {
      if (targetUid == null) return;

      // ✅ Для чат-уведомлений используем upsert по chatId
      // чтобы НЕ создавать новый документ при каждом сообщении (спам счётчика)
      final chatId = data?['chatId'];
      if (type == 'chat' && chatId != null) {
        // Обновляем или создаём один документ на чат
        final docId = 'chat_$chatId';
        final senderId = data?['senderId'] ?? UserService.currentUid;
        await _db.collection('users').doc(targetUid).collection('notifications').doc(docId).set({
          'title': title,
          'body': body,
          'timestamp': FieldValue.serverTimestamp(),
          'type': type,
          'isRead': false,
          'senderId': senderId,
          'data': data,
        }, SetOptions(merge: true)); // merge:true для надёжного upsert — совместимо с Firestore rules
        return;
      }

      // Все остальные типы уведомлений отправляем через Cloud Function
      final callable = FirebaseFunctions.instance.httpsCallable('sendSystemNotification');
      await callable.call({
        'targetUid': targetUid,
        'title': title,
        'body': body,
        'type': type,
        'payload': data,
      });
    } catch (e, stack) {
      debugPrint('[NotificationService] Error saving notification: $e');
      FirebaseCrashlytics.instance.recordError(
        e,
        stack,
        reason: 'Error saving notification to Firestore',
        information: [
          'title: $title',
          'type: $type',
          'targetUid: $targetUid'
        ],
      );
      rethrow;
    }
  }

  static Stream<List<NotificationModel>> getNotificationsStream() {
    final uid = UserService.currentUid;
    if (uid == null) return Stream.value([]);

    return _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('timestamp', descending: true)
        .limit(100) // 🔒 Без лимита — при 1000+ уведомлениях всё скачивается каждый раз
        .snapshots()
        .map((snap) => snap.docs.map((doc) => NotificationModel.fromMap(doc.data(), doc.id)).toList());
  }

  static Stream<int> getUnreadNotificationsCountStream() {
    final uid = UserService.currentUid;
    if (uid == null) return Stream.value(0);

    return _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  static Future<void> markAsRead(String id) async {
    final uid = UserService.currentUid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).collection('notifications').doc(id).update({'isRead': true});
  }

  static Future<void> deleteNotification(String id) async {
    final uid = UserService.currentUid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).collection('notifications').doc(id).delete();
  }

  static Future<void> markAllAsRead() async {
    final uid = UserService.currentUid;
    if (uid == null) return;
    final batch = _db.batch();
    final unread = await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('isRead', isEqualTo: false)
        .get();
    for (var doc in unread.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  static void notify(BuildContext context, String title, String body, {bool isSuccess = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title, 
                style: const TextStyle(
                  fontWeight: FontWeight.w700, 
                  color: Color(0xFF1E293B),
                  fontSize: 14,
                )
              ),
              const SizedBox(height: 2),
              Text(
                body, 
                style: const TextStyle(
                  fontSize: 13, 
                  color: Color(0xFF667085),
                  fontWeight: FontWeight.w500,
                )
              ),
            ],
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 8,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 70), // Сделали чуть выше для удобства
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.05), width: 1),
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  static Future<void> _onForegroundMessage(RemoteMessage message) async {
    AnalyticsService.logPushNavigation('push_received', extra: {
      'message_id': message.messageId ?? '',
      'type': message.data['type'] ?? '',
      'state': 'foreground'
    });

    // Пуш чужого аккаунта на этом устройстве не должен ни показываться (в
    // баннере лежит текст чужой переписки), ни менять статусы сообщений.
    if (!_isPushForCurrentUser(message)) {
      debugPrint('[FCM] Пуш адресован другому аккаунту (receiverId != текущий uid) — игнорируем');
      return;
    }

    await _handleDataMessage(message);

    final RemoteNotification? notification = message.notification;
    if (notification == null) return; // data-only message — nothing to display

    // Don't show local banner if user is already in this chat
    final incomingChatId = message.data['chatId'];
    if (incomingChatId != null && incomingChatId == ChatService.activeChatId) return;

    // P12 FIX: removed `android != null` guard — iOS foreground also shows local banner
    final String payload = Uri(
      queryParameters: Map<String, String>.from(message.data),
    ).query;

    await _notificationsPlugin.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'high_importance_channel',
          'High Importance Notifications',
          channelDescription: 'Important app notifications.',
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          // Show heads-up notification (peek)
          fullScreenIntent: false,
          enableVibration: true,
          playSound: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          interruptionLevel: InterruptionLevel.active,
        ),
      ),
      payload: payload,
    );
  }

  /// Call this from the first screen's [initState] (after a short delay so the
  /// navigator is fully built) to handle terminated-state notification taps.
  static void handlePendingNavigation() {
    final data = _pendingNavigationData;
    if (data == null) return;
    _pendingNavigationData = null; // consume once
    // Small delay — navigator needs 1 frame to be ready
    Future.delayed(const Duration(milliseconds: 600), () {
      if (navigatorKey.currentState != null) {
        debugPrint('[FCM] Processing pending terminated-state navigation');
        _navigateToChat(data);
      } else {
        debugPrint('[FCM] navigatorKey still null after delay — skipping pending nav');
      }
    });
  }
  
  // ===================== TOPICS =====================

  static Future<void> subscribeToTopic(String topic) async {
    await _messaging.subscribeToTopic(topic);
    debugPrint('Subscribed to topic: $topic ✅');
  }

  static Future<void> unsubscribeFromTopic(String topic) async {
    await _messaging.unsubscribeFromTopic(topic);
    debugPrint('Unsubscribed from topic: $topic ❌');
  }

  // ===================== SUBSCRIPTION MANAGER =====================

  static Future<void> toggleCategorySubscription(String category, bool subscribe) async {
    // Normalize category name for topic (no spaces, lowercase)
    final topic = 'cat_${category.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}';
    if (subscribe) {
      await subscribeToTopic(topic);
    } else {
      await unsubscribeFromTopic(topic);
    }
    
    // Save preference to Firestore for persistence across devices
    final uid = UserService.currentUid;
    if (uid != null) {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'subscriptions': {
          category: subscribe,
        }
      }, SetOptions(merge: true));
    }
  }
}

// Обязательная аннотация для FCM background handler на Android — без неё
// AOT-компилятор в релизной сборке может не найти точку входа для колбэка,
// вызываемого из нативного кода при закрытом/свёрнутом приложении.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Handling background message: ${message.messageId}');

  // Фоновый handler выполняется в ОТДЕЛЬНОМ isolate без уже инициализированного
  // Firebase основного приложения — нужна собственная инициализация, иначе
  // любой вызов Firebase* (включая AnalyticsService ниже) кидает исключение.
  // Раньше именно так и было: логирование аналитики здесь стояло ДО какой-либо
  // инициализации Firebase — в реальном background/killed сценарии оно скорее
  // всего просто падало молча (RemoteMessage handler глотает необработанные
  // ошибки на нативной стороне), то есть push_received с state:background
  // мог никогда не долетать до аналитики.
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('[BG_HANDLER] Firebase.initializeApp error (possibly already initialized): $e');
  }

  try {
    AnalyticsService.logPushNavigation('push_received', extra: {
      'message_id': message.messageId ?? '',
      'type': message.data['type'] ?? '',
      'state': 'background'
    });
  } catch (e) {
    debugPrint('[BG_HANDLER] Analytics error: $e');
  }

  // ✅ WhatsApp-style "доставлено" (2 серые галочки) должно ставиться, как
  // только сообщение реально дошло до устройства получателя — вне зависимости
  // от того, открыто приложение или нет. Раньше markAsDelivered вызывался
  // ТОЛЬКО из foreground-обработчика (_onForegroundMessage/_handleDataMessage):
  // если у получателя приложение было свёрнуто или закрыто в момент прихода
  // сообщения, статус молча оставался на "1 серая" вплоть до момента, когда
  // получатель сам открывал чат — и тогда сразу перескакивал на "2 синие",
  // пропуская промежуточное "доставлено" целиком.
  try {
    final chatId = message.data['chatId'];
    final senderId = message.data['senderId'];
    if (message.data['type'] == 'chat' &&
        chatId != null && chatId.isNotEmpty &&
        senderId != null && senderId.isNotEmpty) {
      // Те же две проверки, что и в foreground: пуш, адресованный другому
      // аккаунту (устройство, где он раньше логинился), и «эхо» собственного
      // сообщения не должны проставлять статусы — иначе отправитель получает
      // галочки доставки/прочтения сам себе.
      if (!NotificationService._isPushForCurrentUser(message)) {
        debugPrint('[BG_HANDLER] Пуш адресован другому аккаунту — пропускаем markAsDelivered');
      } else if (senderId == UserService.currentUid) {
        debugPrint('[BG_HANDLER] Эхо собственного сообщения — пропускаем markAsDelivered');
      } else {
        await ChatService.markAsDelivered(senderId, chatId);
      }
    }
  } catch (e) {
    debugPrint('[BG_HANDLER] markAsDelivered error: $e');
  }
}
