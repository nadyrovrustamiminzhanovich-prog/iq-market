import 'dart:async';
import 'package:flutter/material.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AppConfigProvider with ChangeNotifier {
  static const List<String> supportedLanguages = ['Русский', 'Қазақша', 'Уйғурчә'];
  static String normalizeLanguage(String? lang) =>
      (lang != null && supportedLanguages.contains(lang)) ? lang : 'Русский';
  static Locale _localeForLanguage(String lang) {
    const localeMap = {
      'Русский': Locale('ru', 'RU'),
      'Қазақша': Locale('kk', 'KZ'),
      'Уйғурчә': Locale('ug'),
    };
    return localeMap[lang] ?? const Locale('ru', 'RU');
  }

  String _language = normalizeLanguage(StorageService.getString('app_lang'));
  String _city = StorageService.getString('user_location') ?? 'Все';
  Set<String> _favoriteIds = Set<String>.from(StorageService.getStringList('favorites') ?? []);
  Set<String> _favoriteDirectoryIds =
      Set<String>.from(StorageService.getStringList('favorite_directory') ?? []);
  Set<String> _blockedUserIds = Set<String>.from(StorageService.getStringList('blockedUserIds') ?? []);
  String? _lastLoadedUid;
  int _favoritesEpoch = 0;
  int _dirFavoritesEpoch = 0;
  Locale _locale = const Locale('ru', 'RU');
  final bool _useFirebase;
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  void Function(String)? onLanguageChanged;

  AppConfigProvider({bool useFirebase = true}) : _useFirebase = useFirebase {
    _locale = _localeForLanguage(_language);
    if (_useFirebase) {
      _checkAndReload();
      FirebaseAuth.instance.authStateChanges().listen((user) {
        _checkAndReload();
      });
    } else {
      _syncLocalForCurrentUid();
    }
  }

  Locale get locale => _locale;

  void setLocale(Locale loc) {
    _locale = loc;
    notifyListeners();
  }

  String get language => _language;
  String get city => _city;

  void _scheduleCheckIfUidChanged() {
    if (!_useFirebase) return;
    if (UserService.currentUid != _lastLoadedUid) {
      Future.microtask(_checkAndReload);
    }
  }

  Set<String> get favoriteIds {
    _scheduleCheckIfUidChanged();
    return _favoriteIds;
  }

  Set<String> get favoriteDirectoryIds {
    _scheduleCheckIfUidChanged();
    return _favoriteDirectoryIds;
  }

  Set<String> get blockedUserIds {
    _scheduleCheckIfUidChanged();
    return _blockedUserIds;
  }

  bool get isDarkMode => StorageService.getString('theme') == 'Dark';

  void _syncLocalForCurrentUid() {
    final uid = UserService.currentUid;
    if (uid == _lastLoadedUid) return;
    _lastLoadedUid = uid;
    if (uid != null) {
      _blockedUserIds = Set<String>.from(StorageService.getStringList('blockedUserIds_$uid') ?? []);
      _favoriteIds = Set<String>.from(StorageService.getStringList('favorites_$uid') ?? []);
      _favoriteDirectoryIds =
          Set<String>.from(StorageService.getStringList('favorite_directory_$uid') ?? []);
    } else {
      _favoriteIds = Set<String>.from(StorageService.getStringList('favorites') ?? []);
      _favoriteDirectoryIds =
          Set<String>.from(StorageService.getStringList('favorite_directory') ?? []);
      _blockedUserIds = Set<String>.from(StorageService.getStringList('blockedUserIds') ?? []);
    }
  }

  Future<void> _checkAndReload() async {
    final uid = UserService.currentUid;
    if (uid != _lastLoadedUid) {
      _syncLocalForCurrentUid();
      if (uid != null && _useFirebase) {
        await _loadFavoritesFromFirestore();
      } else {
        notifyListeners();
      }
    }
  }

  Future<void> forceReload() async {
    _lastLoadedUid = null;
    await _checkAndReload();
  }

  void setLanguage(String lang) {
    final normalized = normalizeLanguage(lang);
    if (_language == normalized) return;
    _language = normalized;
    StorageService.setString('app_lang', normalized);

    _locale = _localeForLanguage(normalized);

    notifyListeners();
    _syncToFirestore({'language': normalized});
    onLanguageChanged?.call(normalized);
  }

  void setCity(String city) {
    _city = city;
    StorageService.setString('user_location', city);
    notifyListeners();
    _syncToFirestore({'location': city});
  }

  Future<void> _syncToFirestore(Map<String, dynamic> data) async {
    if (!_useFirebase) return;
    final uid = UserService.currentUid;
    if (uid != null) {
      try {
        await _db.collection('users').doc(uid).set(data, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Error syncing config to Firestore: $e');
      }
    }
  }

  Future<void> _loadFavoritesFromFirestore() async {
    if (!_useFirebase) return;
    final uid = UserService.currentUid;
    if (uid == null) return;
    final startEpoch = _favoritesEpoch;
    final startDirEpoch = _dirFavoritesEpoch;
    final startUid = uid;

    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;

        // Применяем favoriteIds из Firestore только если за время запроса
        // не сменился пользователь и не было локальных изменений избранного.
        final List<dynamic>? firestoreFavorites = data['favoriteIds'];
        if (firestoreFavorites != null &&
            UserService.currentUid == startUid &&
            _favoritesEpoch == startEpoch) {
          _favoriteIds.addAll(firestoreFavorites.map((e) => e.toString()));
          StorageService.setStringList('favorites_$uid', _favoriteIds.toList());
        }

        final List<dynamic>? firestoreDirFavorites = data['favoriteDirectoryIds'];
        if (firestoreDirFavorites != null &&
            UserService.currentUid == startUid &&
            _dirFavoritesEpoch == startDirEpoch) {
          _favoriteDirectoryIds.addAll(firestoreDirFavorites.map((e) => e.toString()));
          StorageService.setStringList(
              'favorite_directory_$uid', _favoriteDirectoryIds.toList());
        }

        // Sync blocked users
        final List<dynamic>? firestoreBlocked = data['blockedUserIds'];
        if (firestoreBlocked != null && UserService.currentUid == startUid) {
          _blockedUserIds.addAll(firestoreBlocked.map((e) => e.toString()));
          StorageService.setStringList('blockedUserIds_$uid', _blockedUserIds.toList());
        }

        // Sync location
        final String? firestoreLocation = data['location'];
        if (firestoreLocation != null && firestoreLocation.isNotEmpty) {
          _city = firestoreLocation;
          StorageService.setString('user_location', firestoreLocation);
        }

        // Sync language
        final String? firestoreLanguage = data['language'];
        if (firestoreLanguage != null && firestoreLanguage.isNotEmpty) {
          final normalizedFirestoreLang = normalizeLanguage(firestoreLanguage);
          if (_language != normalizedFirestoreLang) {
            _language = normalizedFirestoreLang;
            StorageService.setString('app_lang', normalizedFirestoreLang);
            _locale = _localeForLanguage(normalizedFirestoreLang);
            onLanguageChanged?.call(normalizedFirestoreLang);
          }
        }

        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading favorites/config from Firestore: $e');
    }
  }

  void _saveFavoritesLocally(String? uid) {
    if (uid != null) {
      StorageService.setStringList('favorites_$uid', _favoriteIds.toList());
    } else {
      StorageService.setStringList('favorites', _favoriteIds.toList());
    }
  }

  Future<void> toggleFavorite(String id) async {
    if (id.trim().isEmpty) return;
    _syncLocalForCurrentUid();
    final bool added = !_favoriteIds.contains(id);
    if (added) {
      _favoriteIds.add(id);
    } else {
      _favoriteIds.remove(id);
    }
    _favoritesEpoch++;

    final uid = UserService.currentUid;
    _saveFavoritesLocally(uid);
    notifyListeners();

    if (uid != null && _useFirebase) {
      try {
        await _db.collection('users').doc(uid).update({
          'favoriteIds': added ? FieldValue.arrayUnion([id]) : FieldValue.arrayRemove([id]),
        });
      } on FirebaseException catch (e) {
        if (e.code == 'not-found') {
          try {
            await _db.collection('users').doc(uid).set({
              'favoriteIds': _favoriteIds.toList(),
            }, SetOptions(merge: true));
          } catch (innerErr) {
            debugPrint('Error syncing favorites fallback set to Firestore: $innerErr');
          }
        } else {
          debugPrint('Error syncing favorites to Firestore: $e');
        }
      } catch (e) {
        debugPrint('Error syncing favorites to Firestore: $e');
      }
    }
  }

  /// Идемпотентное удаление (в отличие от toggleFavorite не инвертирует состояние при повторе).
  Future<void> removeFavorites(Iterable<String> ids) async {
    _syncLocalForCurrentUid();
    final removedList = <String>[];
    for (final id in ids) {
      if (_favoriteIds.remove(id)) {
        removedList.add(id);
      }
    }
    if (removedList.isEmpty) return;

    _favoritesEpoch++;
    final uid = UserService.currentUid;
    _saveFavoritesLocally(uid);
    notifyListeners();

    if (uid != null && _useFirebase) {
      try {
        await _db.collection('users').doc(uid).update({
          'favoriteIds': FieldValue.arrayRemove(removedList),
        });
      } on FirebaseException catch (e) {
        if (e.code == 'not-found') {
          try {
            await _db.collection('users').doc(uid).set({
              'favoriteIds': _favoriteIds.toList(),
            }, SetOptions(merge: true));
          } catch (innerErr) {
            debugPrint('Error removing favorites fallback set to Firestore: $innerErr');
          }
        } else {
          debugPrint('Error removing favorites from Firestore: $e');
        }
      } catch (e) {
        debugPrint('Error removing favorites from Firestore: $e');
      }
    }
  }

  void blockUser(String userId) async {
    if (userId.isEmpty || userId == UserService.currentUid) return;
    _syncLocalForCurrentUid();
    _blockedUserIds.add(userId);

    final uid = UserService.currentUid;
    if (uid != null) {
      StorageService.setStringList('blockedUserIds_$uid', _blockedUserIds.toList());
    } else {
      StorageService.setStringList('blockedUserIds', _blockedUserIds.toList());
    }
    notifyListeners();

    if (uid != null && _useFirebase) {
      try {
        await _db.collection('users').doc(uid).set({
          'blockedUserIds': _blockedUserIds.toList(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Error syncing blockedUserIds to Firestore: $e');
      }
    }
  }

  void unblockUser(String userId) async {
    if (userId.isEmpty) return;
    _syncLocalForCurrentUid();
    _blockedUserIds.remove(userId);

    final uid = UserService.currentUid;
    if (uid != null) {
      StorageService.setStringList('blockedUserIds_$uid', _blockedUserIds.toList());
    } else {
      StorageService.setStringList('blockedUserIds', _blockedUserIds.toList());
    }
    notifyListeners();

    if (uid != null && _useFirebase) {
      try {
        await _db.collection('users').doc(uid).set({
          'blockedUserIds': _blockedUserIds.toList(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Error syncing blockedUserIds to Firestore: $e');
      }
    }
  }

  bool isUserBlocked(String userId) {
    _scheduleCheckIfUidChanged();
    return _blockedUserIds.contains(userId);
  }

  bool isFavorite(String id) {
    _scheduleCheckIfUidChanged();
    return _favoriteIds.contains(id);
  }

  bool isDirectoryFavorite(String id) {
    _scheduleCheckIfUidChanged();
    return _favoriteDirectoryIds.contains(id);
  }

  void _saveDirectoryFavoritesLocally(String? uid) {
    if (uid != null) {
      StorageService.setStringList(
          'favorite_directory_$uid', _favoriteDirectoryIds.toList());
    } else {
      StorageService.setStringList(
          'favorite_directory', _favoriteDirectoryIds.toList());
    }
  }

  Future<void> toggleDirectoryFavorite(String id) async {
    if (id.trim().isEmpty) return;
    _syncLocalForCurrentUid();
    final bool added = !_favoriteDirectoryIds.contains(id);
    if (added) {
      _favoriteDirectoryIds.add(id);
    } else {
      _favoriteDirectoryIds.remove(id);
    }
    _dirFavoritesEpoch++;

    final uid = UserService.currentUid;
    _saveDirectoryFavoritesLocally(uid);
    notifyListeners();

    if (uid != null && _useFirebase) {
      try {
        await _db.collection('users').doc(uid).update({
          'favoriteDirectoryIds':
              added ? FieldValue.arrayUnion([id]) : FieldValue.arrayRemove([id]),
        });
      } on FirebaseException catch (e) {
        if (e.code == 'not-found') {
          try {
            await _db.collection('users').doc(uid).set({
              'favoriteDirectoryIds': _favoriteDirectoryIds.toList(),
            }, SetOptions(merge: true));
          } catch (innerErr) {
            debugPrint(
                'Error syncing directory favorites fallback set: $innerErr');
          }
        } else {
          debugPrint('Error syncing directory favorites to Firestore: $e');
        }
      } catch (e) {
        debugPrint('Error syncing directory favorites to Firestore: $e');
      }
    }
  }

  Future<void> removeDirectoryFavorites(Iterable<String> ids) async {
    _syncLocalForCurrentUid();
    final removedList = <String>[];
    for (final id in ids) {
      if (_favoriteDirectoryIds.remove(id)) {
        removedList.add(id);
      }
    }
    if (removedList.isEmpty) return;

    _dirFavoritesEpoch++;
    final uid = UserService.currentUid;
    _saveDirectoryFavoritesLocally(uid);
    notifyListeners();

    if (uid != null && _useFirebase) {
      try {
        await _db.collection('users').doc(uid).update({
          'favoriteDirectoryIds': FieldValue.arrayRemove(removedList),
        });
      } on FirebaseException catch (e) {
        if (e.code == 'not-found') {
          try {
            await _db.collection('users').doc(uid).set({
              'favoriteDirectoryIds': _favoriteDirectoryIds.toList(),
            }, SetOptions(merge: true));
          } catch (innerErr) {
            debugPrint(
                'Error removing directory favorites fallback set: $innerErr');
          }
        } else {
          debugPrint('Error removing directory favorites: $e');
        }
      } catch (e) {
        debugPrint('Error removing directory favorites: $e');
      }
    }
  }
}
