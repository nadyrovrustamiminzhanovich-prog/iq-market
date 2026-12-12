import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/services/notification_service.dart';

class UserService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static String? mockUid;

  // Collection reference
  static CollectionReference get users => _db.collection('users');

  /// Check if the user is authenticated
  static bool get isLoggedIn => _auth.currentUser != null;
  static String? get currentUid => mockUid ?? _auth.currentUser?.uid;

  /// Creates or updates a user document in Firestore after login/registration
  static Future<bool> syncUserAfterLogin({
    required String name,
    String? email,
    String? photoUrl,
    String? phone,
    bool isVerified = false,
    String? accountType,
    String? language,
    bool isLanguageManuallyChanged = false,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return false;

    try {
      final docRef = users.doc(user.uid);
      final docSnap = await docRef.get();

      if (!docSnap.exists) {
        // Create new user profile
        await docRef.set({
          'uid': user.uid,
          'name': name,
          'photoUrl': photoUrl ?? user.photoURL ?? '',
          'accountType': accountType ?? 'user', // Standardized
          'isVerified': isVerified,
          'status': 'active',
          'registrationDate': FieldValue.serverTimestamp(),
          'reviewsCount': 0,
          'rating': 5.0, // Стартовый рейтинг — держится/снижается по факту реальных отзывов
          'language': language ?? 'Русский',
        });

        // Save sensitive contact fields to the private subcollection
        await docRef.collection('private').doc('contact').set({
          'phone': phone ?? user.phoneNumber ?? '',
          'email': email ?? user.email ?? '',
          'updated_at': FieldValue.serverTimestamp(),
        });
        return isVerified;
      } else {
        final existingData = docSnap.data() as Map<String, dynamic>?;
        final bool existingVerified = existingData?['isVerified'] == true;

        // Update existing user profile
        Map<String, dynamic> updates = {};
        if (photoUrl != null && photoUrl.isNotEmpty) updates['photoUrl'] = photoUrl;
        if (isVerified && !existingVerified) updates['isVerified'] = true;
        if (accountType != null) updates['accountType'] = accountType;
        if (isLanguageManuallyChanged && language != null) {
          updates['language'] = language;
        }
        // Если документ пользователя был создан раньше (например через fcmToken merge),
        // восстанавливаем недостающие базовые поля — кроме rating/reviewsCount/status,
        // которые запрещены для записи клиентом в 02_users.rules.
        if (UserModel.parseRegistrationDate(existingData) == null) {
          final authCreation = user.metadata.creationTime;
          updates['registrationDate'] =
              (authCreation != null && authCreation.toLocal().year >= 2020)
                  ? Timestamp.fromDate(authCreation)
                  : FieldValue.serverTimestamp();
        }
        if (existingData?['uid'] == null || existingData!['uid'].toString().isEmpty) {
          updates['uid'] = user.uid;
        }
        if ((existingData?['name'] == null ||
                existingData!['name'].toString().trim().isEmpty) &&
            name.trim().isNotEmpty) {
          updates['name'] = name;
        }

        if (updates.isNotEmpty) {
          await docRef.update(updates);
        }

        // Update contact info if email is provided
        if (email != null && email.isNotEmpty) {
          await docRef.collection('private').doc('contact').set({
            'email': email,
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
        return existingVerified || isVerified;
      }
    } catch (e) {
      // Раньше ошибка тут проглатывалась и функция как ни в чём не бывало
      // возвращала isVerified — пользователь оставался залогинен в Firebase
      // Auth, но БЕЗ документа профиля в Firestore, а приложение спокойно
      // вело его на главный экран. Пробрасываем дальше, чтобы вызывающий
      // код (_finalizeLogin) мог остановить вход и показать ошибку.
      debugPrint('Error syncing user after login: $e');
      rethrow;
    }
  }

  /// Get user data stream for real-time updates in UI (профиль, рейтинг,
  /// отзывы, аватар и т.д.).
  ///
  /// НЕ содержит phone/email — эти поля лежат в приватном поддокументе,
  /// читать их нужно отдельно через [getPrivateContact]. Раньше здесь на
  /// КАЖДОЕ обновление стрима шёл ещё один Get() приватного контакта, и UI
  /// ждал оба ответа прежде чем показать данные, которые целиком уже были в
  /// основном документе (rating/reviewsCount) — это давало заметную вспышку
  /// дефолтных значений (рейтинг 5.0, 0 отзывов) на экране профиля перед
  /// настоящими цифрами. Единственный потребитель этого стрима (ProfileScreen)
  /// телефон/email из него не читает вообще.
  static Stream<UserModel?> getUserStream() {
    final uid = currentUid;
    if (uid == null) {
      return Stream.value(null);
    }

    return users.doc(uid).snapshots().map((snap) {
      if (!snap.exists) return null;
      return UserModel.fromMap(snap.data() as Map<String, dynamic>, snap.id);
    });
  }

  /// Контактные поля пользователя (phone/email/telegram) из приватного
  /// документа `users/{uid}/private/contact`.
  ///
  /// Отдельный геттер существует потому, что в основном документе этих полей
  /// НЕТ и быть не может: Firestore rules запрещают владельцу писать
  /// 'phone'/'email' в `users/{uid}` (02_users.rules), поэтому
  /// [updateUserProfile] раскладывает их сюда. Любой экран, читающий телефон
  /// напрямую из основного документа, всегда получит пусто — так и потерялся
  /// номер в «Личных данных». Читать контакты только отсюда.
  ///
  /// Возвращает пустую карту, если документа нет или доступ закрыт (чужой uid).
  static Future<Map<String, dynamic>> getPrivateContact({String? uid}) async {
    final targetUid = uid ?? currentUid;
    if (targetUid == null) return {};
    try {
      final snap =
          await users.doc(targetUid).collection('private').doc('contact').get();
      return snap.data() ?? {};
    } catch (e) {
      debugPrint('[UserService] getPrivateContact failed for $targetUid: $e');
      return {};
    }
  }

  /// Пометить номер как подтверждённый через контакт в Телеграме.
  ///
  /// `verified_phone` живёт в ОСНОВНОМ документе (разрешённое правилами
  /// исключение) — на нём стоит защита от угона номера (`users where
  /// verified_phone == ...`) и его видит админ в карточке пользователя.
  /// Сам телефон дополнительно кладётся в `private/contact` для отображения
  /// в «Личных данных».
  ///
  /// Только цифры: `verified_phone` сравнивается запросами на равенство, поэтому
  /// формат обязан быть единым (без '+' и символов маски).
  static Future<void> markPhoneVerifiedViaTelegram({
    required String phone,
    String telegramUsername = '',
  }) async {
    final uid = currentUid;
    if (uid == null) return;
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    try {
      await users.doc(uid).set({
        'verified_phone': digits,
        'isTelegramVerified': true,
        if (telegramUsername.isNotEmpty) 'telegram_username': telegramUsername,
      }, SetOptions(merge: true));
      await updateUserProfile({'phone': phone});
    } catch (e) {
      debugPrint('[UserService] markPhoneVerifiedViaTelegram failed: $e');
    }
  }

  /// Update specific fields in user profile
  static Future<void> updateUserProfile(Map<String, dynamic> data) async {
    final uid = currentUid;
    if (uid == null) return;
    
    try {
      // Split public and private contact fields
      final Map<String, dynamic> publicData = {};
      final Map<String, dynamic> contactData = {};
      
      final contactFields = ['phone', 'email', 'telegram_chat_id', 'telegramChatId'];
      
      data.forEach((key, value) {
        if (contactFields.contains(key)) {
          contactData[key] = value;
        } else {
          publicData[key] = value;
        }
      });
      
      if (publicData.isNotEmpty) {
        await users.doc(uid).set(publicData, SetOptions(merge: true));
        if (publicData.containsKey('name') || publicData.containsKey('photoUrl')) {
          _syncProfileToChats(uid, name: publicData['name'], photoUrl: publicData['photoUrl']);
        }
      }
      
      if (contactData.isNotEmpty) {
        contactData['updated_at'] = FieldValue.serverTimestamp();
        await users.doc(uid).collection('private').doc('contact').set(
          contactData,
          SetOptions(merge: true),
        );
      }
    } catch (e) {
      debugPrint('Error updating user profile: $e');
      rethrow;
    }
  }

  /// Синхронизация нового имени/аватарки по всем диалогам пользователя
  static Future<void> _syncProfileToChats(String uid, {String? name, String? photoUrl}) async {
    try {
      final chatsSnap = await _db.collection('chats').where('users', arrayContains: uid).get();
      if (chatsSnap.docs.isEmpty) return;

      final batch = _db.batch();
      for (var doc in chatsSnap.docs) {
        final Map<String, dynamic> updates = {};
        if (name != null) updates['name_$uid'] = name;
        if (photoUrl != null) updates['avatar_$uid'] = photoUrl;
        if (updates.isNotEmpty) {
          batch.update(doc.reference, updates);
        }
      }
      await batch.commit();
      debugPrint('[UserService] Synced updated profile to ${chatsSnap.docs.length} active chats ✅');
    } catch (e) {
      debugPrint('[UserService] Error syncing profile to chats: $e');
    }
  }

  /// Get all users (Admin only)
  static Stream<List<UserModel>> getAllUsersStream() {
    return users.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
      list.sort((a, b) => b.effectiveRegistrationDate.compareTo(a.effectiveRegistrationDate));
      return list;
    });
  }

  /// Admin: Toggle user verification status
  static Future<void> toggleUserVerification(String uid, bool isVerified) async {
    try {
      await users.doc(uid).update({'isVerified': isVerified});
      
      // Notify user about verification status
      NotificationService.saveNotificationToFirestore(
        uid: uid,
        title: isVerified ? 'Профиль подтвержден! ✅' : 'Статус подтверждения изменен',
        body: isVerified 
          ? 'Поздравляем! Ваш профиль успешно прошел проверку и получил статус подтвержденного.' 
          : 'Ваш статус верификации был обновлен администратором.',
        type: 'driver_verified', // Using this type for icon/color
      ).catchError((e) {
        debugPrint('[USER_SERVICE] toggleUserVerification notification failed: $e');
      });
    } catch (e) {
      debugPrint('Error toggling user verification: $e');
    }
  }

  /// Admin: Toggle user ban status
  static Future<void> toggleUserBan(String uid, bool isBanned) async {
    try {
      await users.doc(uid).update({'status': isBanned ? 'banned' : 'active'});
      
      if (isBanned) {
        NotificationService.saveNotificationToFirestore(
          uid: uid,
          title: 'Ваш аккаунт заблокирован ❌',
          body: 'Ваш профиль был заблокирован администратором за нарушение правил сообщества.',
          type: 'ad_rejected',
        ).catchError((e) {
          debugPrint('[USER_SERVICE] toggleUserBan notification failed: $e');
        });
      }
    } catch (e) {
      debugPrint('Error toggling user ban: $e');
    }
  }

  /// Admin: Toggle Admin role
  static Future<void> toggleUserAdmin(String uid, bool isAdmin) async {
    try {
      await users.doc(uid).update({'accountType': isAdmin ? 'admin' : 'user'});
    } catch (e) {
      debugPrint('Error toggling admin role: $e');
    }
  }


  /// Восстанавливает registrationDate в Firestore из Firebase Auth metadata,
  /// если у текущего авторизованного пользователя это поле отсутствует.
  static Future<DateTime?> backfillRegistrationDateIfMissing(UserModel user) async {
    if (user.hasRegistrationDate) return user.registrationDate;
    final authUser = _auth.currentUser;
    if (authUser == null || authUser.uid != user.uid) return null;
    final creationTime = authUser.metadata.creationTime;
    if (creationTime == null || creationTime.toLocal().year < 2020) return null;
    try {
      await users.doc(user.uid).update({
        'registrationDate': Timestamp.fromDate(creationTime),
      });
      return creationTime;
    } catch (e) {
      debugPrint('Error backfilling registrationDate: $e');
      return null;
    }
  }

  /// Get user by ID (for seller info)
  static Future<UserModel?> getUserById(String uid) async {
    if (uid.isEmpty) return null;
    try {
      final doc = await users.doc(uid).get();
      if (!doc.exists) return null;
      final mainData = Map<String, dynamic>.from(doc.data() as Map);

      String phone = '';
      String email = '';

      try {
        final contactSnap = await users.doc(uid).collection('private').doc('contact').get();
        if (contactSnap.exists) {
          final contactData = contactSnap.data() as Map<String, dynamic>;
          phone = contactData['phone'] ?? '';
          email = contactData['email'] ?? '';
        }
      } catch (e) {
        debugPrint('[UserService] Contact info access restricted for uid: $uid');
      }

      mainData['phone'] = phone;
      mainData['email'] = email;

      return UserModel.fromMap(mainData, doc.id);
    } catch (e) {
      debugPrint('Error getting user by id: $e');
      return null;
    }
  }

  /// Delete user data (for compliance/deletion).
  ///
  /// Ошибки НЕ глушим и пробрасываем вызывающему — раньше здесь был catch,
  /// который проглатывал любую ошибку и всё равно возвращал управление;
  /// вызывающий код (profile_settings_screen.dart) шёл дальше и удалял сам
  /// Auth-аккаунт, даже если данные не удалились. Теперь вызывающий обязан
  /// сам решить, что делать при ошибке (и не должен ничего удалять после —
  /// см. ниже, Cloud Function теперь удаляет Auth-аккаунт сама).
  static Future<void> deleteUserData() async {
    final uid = currentUid;
    if (uid == null) return;

    // 1. Объявления, фото и видео — этим должен заниматься клиент: ему
    // нужен доступ к Storage для самих файлов, не только к Firestore.
    await AdService.deleteUserAds(uid);

    // 2. Cloud Function 'deleteUserAccount' рекурсивно чистит users/{uid} со
    // ВСЕМИ подколлекциями (private/contact — телефон/email, notifications),
    // отзывы (написанные пользователем и о нём) и в конце сама удаляет
    // Auth-аккаунт. Клиент этого сделать не может: подколлекции не удаляются
    // вместе с родительским документом сами по себе, а удалять чужие отзывы
    // о себе клиенту не положено правилами.
    final callable = FirebaseFunctions.instance.httpsCallable('deleteUserAccount');
    await callable.call();

    debugPrint('User data, ads and account deleted for $uid ✅');
  }
}
