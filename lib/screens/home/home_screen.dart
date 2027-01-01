import 'dart:async';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/services/search_service.dart';
import 'package:iqmarket/utils/realtime_feed_merger.dart';
import 'package:iqmarket/services/notification_service.dart';
import 'package:iqmarket/services/chat_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/data/kazakhstan_locations.dart';
import 'package:iqmarket/widgets/home/useful_nearby_home.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_global_search_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_list_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/useful_nearby_screen.dart';
import 'package:iqmarket/widgets/home/categories_home.dart';
import 'package:iqmarket/widgets/home/home_promo_banner.dart';
import 'package:iqmarket/widgets/home/home_tab_switcher.dart';
import 'package:iqmarket/widgets/home/popular_organizations_home.dart';
import 'package:iqmarket/widgets/home/search_bar_home.dart';
import 'package:iqmarket/widgets/post_ad/location_selector.dart';
import 'package:iqmarket/widgets/home/voice_search_bottom_sheet.dart';
import 'package:iqmarket/widgets/product_card.dart';
import 'package:iqmarket/widgets/home/home_filters.dart';
import 'package:iqmarket/screens/chats_list_screen.dart';
import 'package:iqmarket/screens/favorites_screen.dart';
import 'package:iqmarket/screens/notifications_screen.dart';
import 'package:iqmarket/screens/post_ad_screen.dart';
import 'package:iqmarket/screens/product_details_screen.dart';
import 'package:iqmarket/screens/profile_screen.dart';
import 'package:iqmarket/screens/admin/admin_panel_screen.dart';
import 'package:iqmarket/widgets/admin/ad_viewers_sheet.dart';
import 'package:iqmarket/theme/app_theme.dart';
import 'package:iqmarket/screens/login_screen.dart';
import 'package:iqmarket/services/auth_service.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/feed_cache_service.dart';
import 'package:iqmarket/services/version_service.dart';
import 'package:iqmarket/widgets/auth_gate_bottom_sheet.dart';
import 'package:iqmarket/widgets/update_available_sheet.dart';

class IQMarketHome extends StatefulWidget {
  const IQMarketHome({super.key});

  @override
  State<IQMarketHome> createState() => _IQMarketHomeState();
}

class _IQMarketHomeState extends State<IQMarketHome> with WidgetsBindingObserver {
  Timer? _activeHeartbeatTimer;
  int _currentIndex = 0;
  int _homeTabIndex = 0; // 0 = Объявления, 1 = Полезное рядом
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _dirSearchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // Directory (Полезное рядом) State
  String _dirSearchQuery = '';
  List<DirectoryItemModel> _directoryItems = [];
  bool _directoryLoading = false;
  bool _directoryLoaded = false;
  String? _directoryError;
  String? _directoryLoadedCity;

  // Filters State
  String _selectedCategory = 'Все';
  String? _selectedSubCategory;
  Map<String, int> _subCategoryCounts = {};
  int _categoryTotalCount = 0;
  String _searchQuery = '';
  String _sortBy = 'newest';
  double? _minPrice, _maxPrice;
  String _selectedCondition = 'Все';

  late stt.SpeechToText _speech;
  Timer? _searchDebounce;

  // ✅ Кэш пользователя: вместо постоянного Firestore-watcher-а в BottomNav
  // загружаем данные один раз при открытии экрана
  UserModel? _cachedUser;
  bool _isAdmin = false;
  StreamSubscription? _authSubscription;
  StreamSubscription<QuerySnapshot>? _realtimeAdsSub;
  bool _isFetchingPage = false;
  int _fetchGeneration = 0;
  bool _showingCachedPlaceholder = false;
  bool _wasAuthenticated = false;
  bool _isUpdateSheetShowing = false;

  static const _firstPageSize = 50;
  static const _nextPageSize = 30;
  Set<String>? _lastBlockedUserIds;

  // NotificationService.getUnreadNotificationsCountStream() и
  // ChatService.getUnreadMessagesCountStream() возвращают НОВЫЙ Stream на
  // каждый вызов (не мемоизированы внутри сервиса) — вызов внутри build()
  // означает, что каждый rebuild этого экрана (а он завязан на
  // Provider.of<AppConfigProvider>(listen:true), т.е. перестраивается на
  // любой избранное/фильтр/язык) гасил и заново открывал ДВА
  // Firestore-listener'а ради крошечного бейджа с числом. Кэшируем по uid —
  // пересоздаём стрим только когда реально сменился пользователь (логин/
  // логаут), а не на каждый rebuild.
  String? _notifStreamUid;
  Stream<int>? _notifCountStream;
  Stream<int> get _unreadNotificationsStream {
    final uid = UserService.currentUid;
    if (_notifCountStream == null || _notifStreamUid != uid) {
      _notifStreamUid = uid;
      _notifCountStream = NotificationService.getUnreadNotificationsCountStream();
    }
    return _notifCountStream!;
  }

  String? _chatBadgeStreamUid;
  Stream<int>? _chatBadgeCountStream;
  Stream<int> get _unreadMessagesStream {
    final uid = UserService.currentUid;
    if (_chatBadgeCountStream == null || _chatBadgeStreamUid != uid) {
      _chatBadgeStreamUid = uid;
      _chatBadgeCountStream = ChatService.getUnreadMessagesCountStream();
    }
    return _chatBadgeCountStream!;
  }

  bool _areSetsEqual(Set<String> a, Set<String> b) {
    if (a.length != b.length) return false;
    return a.containsAll(b);
  }
  
  // В версии 5.1.1 параметры передаются иначе, либо оставляем пустым, если используем refresh()
  final PagingController<DocumentSnapshot?, AdModel> _pagingController = 
      PagingController(firstPageKey: null, invisibleItemsThreshold: 10);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startHeartbeat();
    _speech = stt.SpeechToText();

    // ⚡ 0ms Stale-While-Revalidate: Мгновенное наполнение ленты из кэша (0 миллисекунд!)
    final initConfig = Provider.of<AppConfigProvider>(context, listen: false);
    final cached = FeedCacheService.getCachedFeed();
    if (cached != null && cached.isNotEmpty) {
      final String? userCity = initConfig.city == 'Все' ? null : initConfig.city;
      final filteredCached = cached.where((ad) {
        if (initConfig.blockedUserIds.contains(ad.userId)) return false;
        if (userCity != null && ad.location != userCity) return false;
        return true;
      }).toList();
      if (filteredCached.isNotEmpty) {
        _pagingController.itemList = filteredCached;
        _showingCachedPlaceholder = true;
      }
    }

    // ⚡ 0ms Offline Cache: мгновенно заполняем «Полезное рядом» из локального кэша
    final cachedDir = DirectoryService.getCachedApprovedItems(
      section: null,
      city: initConfig.city,
    );
    if (cachedDir.isNotEmpty) {
      _directoryItems = cachedDir;
      _directoryLoadedCity = initConfig.city;
    }

    _pagingController.addPageRequestListener((pageKey) {
      _fetchPage(pageKey);
    });

    // ⚡ Stale-While-Revalidate: если данные были показаны из кэша, PagingController
    // не запрашивает первую страницу автоматически, так как itemList не null.
    // Принудительно вызываем фоновую ревалидацию сразу после первого кадра,
    // чтобы получить свежие 50 объявлений и рабочий nextPageKey без паузы.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _revalidateFeed(forceServer: true);
        _loadDirectoryItems(initConfig.city, silent: true);
      }
    });

    // ⚡ Live Realtime Listener: слушаем новые одобренные объявления в реальном времени!
    _initRealtimeAdsListener();
    
    _wasAuthenticated = AuthService.currentUser != null;
    // Subscribe to authentication changes reactively to catch session recovery instantly
    _authSubscription = AuthService.authStateChanges.listen((user) {
      if (user == null && _wasAuthenticated) {
        _wasAuthenticated = false;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (mounted) {
            final config = Provider.of<AppConfigProvider>(context, listen: false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  config.language == 'Қазақша'
                      ? 'Сессия аяқталды. Жүйеге қайта кіріңіз.'
                      : (config.language == 'Уйғурчә'
                          ? 'Сессия аяқталди. Қайта кириң.'
                          : 'Сессия истекла. Войдите заново.'),
                ),
                backgroundColor: Colors.orangeAccent,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );

            await Future.delayed(const Duration(milliseconds: 800));

            if (mounted) {
              // Не стираем весь стек навигации, если пользователь именно сейчас
              // находится в чате (например, попал туда по пуш-уведомлению из
              // холодного старта — NotificationService.handlePendingNavigation()
              // и этот редирект гоняются асинхронно с разными задержками, и без
              // этой проверки был реальный шанс выбросить с только что открытого
              // чата прямо на экран логина).
              if (ChatService.activeChatId != null) {
                debugPrint('[HomeScreen] Пропускаем принудительный редирект на логин — активен чат ${ChatService.activeChatId}');
              } else {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => LoginScreen(lang: config.language)),
                  (route) => false,
                );
              }
            }
          }
        });
      } else if (user != null) {
        _wasAuthenticated = true;
      }
      _loadCachedUser();
    });
    
    // P1 FIX: Process any notification tap that occurred while the app was terminated.
    // Must run post-frame so navigatorKey.currentState is guaranteed non-null.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.handlePendingNavigation();
    });

    // Реактивная подписка на мягкое напоминание об обновлении: сработает
    // независимо от того, успел ли ответ Firestore прийти до открытия HomeScreen
    // или через 1-3 секунды после старта (устраняет гонку).
    VersionService.optionalUpdateNotifier.addListener(_handleOptionalUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleOptionalUpdate());
  }

  void _handleOptionalUpdate() {
    final pendingUpdate = VersionService.optionalUpdateNotifier.value;
    if (pendingUpdate == null || _isUpdateSheetShowing || !mounted) return;
    VersionService.optionalUpdateNotifier.value = null;
    _isUpdateSheetShowing = true;
    UpdateAvailableSheet.show(context, pendingUpdate).whenComplete(() {
      _isUpdateSheetShowing = false;
    });
  }

  Future<void> _loadCachedUser() async {
    final uid = UserService.currentUid;
    if (uid == null) {
      if (mounted) {
        setState(() {
          _cachedUser = null;
          _isAdmin = false;
        });
      }
      return;
    }

    // 1. Synchronously load profile details from SharedPreferences cache for instant rendering
    final cachedName = StorageService.getString('user_name');
    final cachedAccType = StorageService.getString('account_type') ?? 'user';
    final cachedPhoto = StorageService.getString('user_image') ?? '';
    final cachedVerified = StorageService.getBool('is_verified');
    if (cachedName != null && mounted) {
      setState(() {
        _cachedUser = UserModel(
          uid: uid,
          name: cachedName,
          email: '',
          phone: '',
          photoUrl: cachedPhoto,
          accountType: cachedAccType,
          isVerified: cachedVerified,
          status: 'active',
          registrationDate: DateTime.now(),
          lastActive: DateTime.now(),
        );
        _isAdmin = cachedAccType == 'admin';
      });
    }

    // 2. Fetch the fresh profile from Firestore in the background to ensure it is up-to-date
    try {
      final user = await UserService.getUserById(uid);
      if (user != null) {
        if (!user.hasRegistrationDate) {
          UserService.backfillRegistrationDateIfMissing(user);
        }
        if (mounted) {
          setState(() {
            _cachedUser = user;
            _isAdmin = user.accountType == 'admin';
          });
        }
        // Update user's lastActive status globally on app startup
        UserService.updateUserProfile({'lastActive': FieldValue.serverTimestamp()});
        // Save the fresh profile details back to the local cache
        await StorageService.saveProfile(
          user.name,
          user.photoUrl,
          false,
          user.accountType,
          isVerified: user.isVerified,
        );
      }
    } catch (e) {
      debugPrint('Error loading fresh profile: $e');
    }
  }

  Future<void> _fetchPage(
    DocumentSnapshot? pageKey, {
    bool forceServer = false,
    bool mergeWithExisting = false,
  }) async {
    if (pageKey != null && _isFetchingPage) return;
    final int fetchGen = pageKey == null ? ++_fetchGeneration : _fetchGeneration;
    final int pageSize = pageKey == null ? _firstPageSize : _nextPageSize;
    _isFetchingPage = true;
    try {
      final config = Provider.of<AppConfigProvider>(context, listen: false);
      final String? cityFilter = config.city == 'Все' ? null : config.city;
      final String trimmedQuery = _searchQuery.trim();

      // Кросс-языковой поиск (SearchService) — только на первой "странице" и
      // только когда есть текст запроса: сервис сам возвращает готовый
      // ранжированный список без курсорной пагинации, поэтому вся выдача
      // уходит одной последней страницей. При любой ошибке — проваливаемся
      // в старый путь ниже (тот же, что используется для обычного просмотра
      // ленты без поиска), чтобы поиск никогда не блокировал ленту целиком.
      if (trimmedQuery.isNotEmpty && pageKey == null && SearchService.enabled) {
        try {
          final searchResults = await SearchService.search(
            query: trimmedQuery,
            category: _selectedCategory == 'Все' ? null : _selectedCategory,
            city: cityFilter,
            sortBy: _sortBy,
            limit: 100,
          );
          if (!mounted || fetchGen != _fetchGeneration) return;
          final baseFiltered = searchResults.where((ad) {
            if (config.blockedUserIds.contains(ad.userId)) return false;
            if (_minPrice != null && ad.price < _minPrice!) return false;
            if (_maxPrice != null && ad.price > _maxPrice!) return false;
            if (_selectedCondition != 'Все' && ad.condition != _selectedCondition) return false;
            return true;
          }).toList();
          _updateSubCategoryCounts(baseFiltered, reset: true);
          final filtered = _selectedSubCategory == null
              ? baseFiltered
              : baseFiltered
                  .where((ad) => ad.extraFields?['subCategory']?.toString() == _selectedSubCategory)
                  .toList();
          _showingCachedPlaceholder = false;
          _pagingController.value = PagingState<DocumentSnapshot?, AdModel>(
            itemList: filtered,
            nextPageKey: null,
            error: null,
          );
          return;
        } catch (e, stack) {
          debugPrint('[HomeScreen] SearchService failed, falling back to legacy search: $e');
          debugPrint(stack.toString());
        }
      }

      final result = await AdService.getActiveAdsPaginated(
        startAfter: pageKey,
        limit: pageSize,
        category: _selectedCategory,
        city: cityFilter,
        searchQuery: _searchQuery,
        minPrice: _minPrice,
        maxPrice: _maxPrice,
        condition: _selectedCondition,
        sortBy: _sortBy,
        forceServer: forceServer,
      );
      if (!mounted || fetchGen != _fetchGeneration) return;

      final List<AdModel> unfilteredNewItems = List<AdModel>.from(result['ads']).where((ad) {
        return !config.blockedUserIds.contains(ad.userId);
      }).toList();
      _updateSubCategoryCounts(unfilteredNewItems, reset: pageKey == null);
      final List<AdModel> newItems = _selectedSubCategory == null
          ? unfilteredNewItems
          : unfilteredNewItems
              .where((ad) => ad.extraFields?['subCategory']?.toString() == _selectedSubCategory)
              .toList();
      final DocumentSnapshot? lastDoc = result['lastDocument'] as DocumentSnapshot?;
      final bool hasMore = (result['hasMore'] as bool?) ?? (unfilteredNewItems.length >= pageSize);
      final bool fromCacheFallback = result['fromCacheFallback'] == true;
      final bool canAdvance = hasMore && lastDoc != null && lastDoc.id != pageKey?.id;
      final DocumentSnapshot? nextPageKey = canAdvance ? lastDoc : null;

      if (pageKey == null) {
        if (!fromCacheFallback) {
          _showingCachedPlaceholder = false;
        }
        final existingItems = _pagingController.itemList;
        if (mergeWithExisting &&
            !_showingCachedPlaceholder &&
            existingItems != null &&
            existingItems.length > _firstPageSize &&
            _pagingController.nextPageKey != null) {
          final freshIds = newItems.map((a) => a.id).toSet();
          final existingTail = existingItems
              .where((a) => !freshIds.contains(a.id))
              .toList();
          final merged = [...newItems, ...existingTail];
          _pagingController.value = PagingState<DocumentSnapshot?, AdModel>(
            itemList: merged,
            nextPageKey: _pagingController.nextPageKey,
            error: null,
          );
        } else {
          // Первая страница: обновляем PagingState с актуальным nextPageKey
          _pagingController.value = PagingState<DocumentSnapshot?, AdModel>(
            itemList: newItems,
            nextPageKey: nextPageKey,
            error: null,
          );
        }
      } else {
        final existingIds = (_pagingController.itemList ?? const <AdModel>[])
            .map((a) => a.id)
            .toSet();
        final uniqueNewItems = newItems
            .where((ad) => !existingIds.contains(ad.id))
            .toList();
        if (!canAdvance) {
          _pagingController.appendLastPage(uniqueNewItems);
        } else {
          _pagingController.appendPage(uniqueNewItems, nextPageKey);
        }
      }
    } catch (error, stack) {
      debugPrint('Error fetching home page ads: $error');
      debugPrint(stack.toString());
      if (mounted && fetchGen == _fetchGeneration) {
        // В новых версиях ошибку лучше прокидывать через контроллер напрямую
        _pagingController.error = error;
      }
    } finally {
      if (fetchGen == _fetchGeneration) {
        _isFetchingPage = false;
      }
    }
  }

  void _revalidateFeed({bool forceServer = true}) {
    final bool canRevalidate = (_searchQuery.trim().isEmpty) &&
        (_minPrice == null) &&
        (_maxPrice == null) &&
        (_selectedCondition == 'Все') &&
        (_sortBy == 'newest');

    if (canRevalidate && mounted) {
      _fetchPage(
        null,
        forceServer: forceServer,
        mergeWithExisting: !_showingCachedPlaceholder,
      );
    }
  }

  void _initRealtimeAdsListener() {
    _realtimeAdsSub?.cancel();
    final config = Provider.of<AppConfigProvider>(context, listen: false);
    final String? cityFilter = config.city == 'Все' ? null : config.city;

    Query query = FirebaseFirestore.instance
        .collection('ads')
        .where('active', isEqualTo: true)
        .where('status', isEqualTo: 'active');
    if (cityFilter != null) {
      query = query.where('location', isEqualTo: cityFilter);
    }

    _realtimeAdsSub = query
        .orderBy('timestamp', descending: true)
        .limit(20)
        .snapshots()
        .listen((snapshot) {
      _handleRealtimeAdsUpdate(snapshot);
    }, onError: (e) {
      debugPrint('[HomeScreen] Realtime ads listener error: $e');
    });
  }

  void _handleRealtimeAdsUpdate(QuerySnapshot snapshot) {
    if (!mounted) return;

    final bool canLiveMerge = (_searchQuery.trim().isEmpty) &&
        (_minPrice == null) &&
        (_maxPrice == null) &&
        (_selectedCondition == 'Все') &&
        (_sortBy == 'newest');

    if (!canLiveMerge) return;

    final config = Provider.of<AppConfigProvider>(context, listen: false);
    final String? cityFilter = config.city == 'Все' ? null : config.city;

    final currentItems = _pagingController.itemList;
    if (currentItems == null || currentItems.isEmpty) {
      // На холодном старте не подменяем первую страницу урезанным 20-элементным
      // окном realtime-слушателя — дожидаемся полной 50-элементной загрузки _fetchPage(null).
      if (_isFetchingPage) return;
      final List<AdModel> initialAds = [];
      for (var doc in snapshot.docs) {
        try {
          final ad = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
          if (config.blockedUserIds.contains(ad.userId)) continue;
          if (cityFilter != null && ad.location != cityFilter) continue;
          if (_selectedCategory != 'Все' && ad.category != _selectedCategory) continue;
          if (_selectedSubCategory != null && ad.extraFields?['subCategory']?.toString() != _selectedSubCategory) continue;
          initialAds.add(ad);
        } catch (_) {}
      }
      if (initialAds.isNotEmpty) {
        _pagingController.value = PagingState<DocumentSnapshot?, AdModel>(
          itemList: initialAds,
          nextPageKey: snapshot.docs.length >= 20 ? snapshot.docs.last : null,
          error: null,
        );
        if (_selectedCategory == 'Все' && cityFilter == null) {
          FeedCacheService.saveFeed(initialAds);
        }
      }
      return;
    }

    final List<AdModel> windowAds = [];
    for (var doc in snapshot.docs) {
      try {
        final data = doc.data() as Map<String, dynamic>;
        final ad = AdModel.fromMap(data, doc.id);
        if (config.blockedUserIds.contains(ad.userId)) continue;
        if (cityFilter != null && ad.location != cityFilter) continue;
        if (_selectedCategory != 'Все' && ad.category != _selectedCategory) continue;
        if (_selectedSubCategory != null && ad.extraFields?['subCategory']?.toString() != _selectedSubCategory) continue;
        windowAds.add(ad);
      } catch (e) {
        debugPrint('[HomeScreen] Error parsing realtime ad: $e');
      }
    }

    final List<AdModel> removedAds = [];
    for (final change in snapshot.docChanges) {
      if (change.type == DocumentChangeType.removed) {
        try {
          final raw = change.doc.data();
          if (raw is Map<String, dynamic>) {
            removedAds.add(AdModel.fromMap(raw, change.doc.id));
          }
        } catch (e) {
          debugPrint('[HomeScreen] Error parsing removed realtime ad: $e');
        }
      }
    }

    DateTime? oldestWindowTs;
    if (snapshot.docs.length >= 20 && snapshot.docs.isNotEmpty) {
      try {
        final lastRaw = snapshot.docs.last.data() as Map<String, dynamic>;
        oldestWindowTs = AdModel.fromMap(lastRaw, snapshot.docs.last.id).timestamp;
      } catch (_) {}
    }

    final merged = RealtimeFeedMerger.merge(
      currentItems: currentItems,
      windowAds: windowAds,
      removedAds: removedAds,
      windowLimit: 20,
      oldestWindowTimestamp: oldestWindowTs,
    );

    if (merged.hasChanges) {
      setState(() {
        _pagingController.value = PagingState<DocumentSnapshot?, AdModel>(
          itemList: merged.items,
          nextPageKey: _pagingController.nextPageKey,
          error: _pagingController.error,
        );
      });
      if (_selectedCategory == 'Все' && cityFilter == null) {
        FeedCacheService.saveFeed(merged.items.take(50).toList());
      }
    }
  }

  void _startHeartbeat() {
    _activeHeartbeatTimer?.cancel();
    _activeHeartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _sendHeartbeat();
    });
    // Send immediate heartbeat on start/resume
    _sendHeartbeat();
  }

  void _stopHeartbeat() {
    _activeHeartbeatTimer?.cancel();
    _activeHeartbeatTimer = null;
  }

  void _sendHeartbeat() {
    final uid = UserService.currentUid;
    if (uid != null) {
      UserService.updateUserProfile({'lastActive': FieldValue.serverTimestamp()}).catchError((e) {
        debugPrint('[Heartbeat] Error updating lastActive: $e');
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startHeartbeat();
      _initRealtimeAdsListener();
      // Задержка 300мс после пробуждения экрана, чтобы сетевой стек успел восстановить сокет
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) {
          _revalidateFeed(forceServer: true);
        }
      });
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _stopHeartbeat();
      _realtimeAdsSub?.cancel();
      // Send one final immediate heartbeat to mark the exact moment they went inactive
      _sendHeartbeat();
    }
  }

  @override
  void dispose() {
    VersionService.optionalUpdateNotifier.removeListener(_handleOptionalUpdate);
    WidgetsBinding.instance.removeObserver(this);
    _stopHeartbeat();
    _realtimeAdsSub?.cancel();
    _authSubscription?.cancel();
    _searchController.dispose();
    _dirSearchController.dispose();
    _scrollController.dispose();
    _pagingController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final config = Provider.of<AppConfigProvider>(context);
    final int safeIndex = _currentIndex > 4 && !_isAdmin ? 0 : (_currentIndex > 5 ? 0 : _currentIndex);

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) setState(() => _currentIndex = 0);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: IndexedStack(
            index: safeIndex,
            children: [
              _buildHomePage(),
              const ChatsListScreen(),
              const SizedBox.shrink(), // Index 2 (Post Ad) - открывается через Navigator
              FavoritesScreen(
                lang: config.language,
                themes: AppTheme.homeThemes,
                currentTheme: 'Light',
                onShowDetails: _showDetails,
              ),
              const SizedBox.shrink(), // Index 4 (Profile) - открывается через Navigator
              if (_isAdmin) const AdminPanelScreen() else const SizedBox.shrink(),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  List<DirectoryItemModel> get _filteredDirectoryItems {
    final q = _dirSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return _directoryItems;
    return _directoryItems.where((item) {
      final haystack = [
        item.title,
        item.subCategory,
        item.address,
        item.city,
        item.description,
      ].join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  Future<void> _loadDirectoryItems(
    String city, {
    bool forceRefresh = false,
    bool silent = false,
  }) async {
    if (_directoryLoading && _directoryLoadedCity == city && !forceRefresh) {
      return;
    }

    final cached = !forceRefresh
        ? DirectoryService.getCachedApprovedItems(section: null, city: city)
        : const <DirectoryItemModel>[];

    if (cached.isNotEmpty) {
      setState(() {
        _directoryItems = cached;
        _directoryLoadedCity = city;
        _directoryLoading = false;
        _directoryError = null;
      });
    } else if (!silent && _directoryItems.isEmpty) {
      setState(() {
        _directoryLoading = true;
        _directoryError = null;
        _directoryLoadedCity = city;
      });
    } else if (forceRefresh && _directoryItems.isEmpty) {
      setState(() {
        _directoryLoading = true;
        _directoryError = null;
        _directoryLoadedCity = city;
      });
    } else {
      _directoryLoadedCity = city;
    }

    try {
      final list = await DirectoryService.getApprovedItems(
        section: null,
        city: city,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _directoryItems = list;
        _directoryLoaded = true;
        _directoryLoading = false;
        _directoryError = null;
        _directoryLoadedCity = city;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (_directoryItems.isEmpty) {
          _directoryError = e.toString();
        } else {
          _directoryError = null;
        }
        _directoryLoading = false;
      });
    }
  }

  void _onHomeTabChanged(int index, AppConfigProvider config) {
    if (_homeTabIndex == index) return;
    setState(() {
      _homeTabIndex = index;
    });
    if (index == 1 &&
        (!_directoryLoaded || _directoryLoadedCity != config.city)) {
      _loadDirectoryItems(config.city);
    }
  }

  Widget _buildHomePage() {
    final config = Provider.of<AppConfigProvider>(context);

    // Refresh paging controller if blocked user list changed
    final currentBlocked = config.blockedUserIds;
    if (_lastBlockedUserIds != null && !_areSetsEqual(_lastBlockedUserIds!, currentBlocked)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _pagingController.refresh();
      });
    }
    _lastBlockedUserIds = Set.from(currentBlocked);

    return RefreshIndicator(
      onRefresh: () async {
        if (_homeTabIndex == 1) {
          await _loadDirectoryItems(config.city, forceRefresh: true);
          return;
        }
        setState(() {
          _selectedCategory = 'Все';
          _selectedSubCategory = null;
          _subCategoryCounts = {};
          _categoryTotalCount = 0;
          _searchQuery = '';
          _searchController.clear();
        });
        config.setCity('Все');
        _initRealtimeAdsListener();
        await _fetchPage(null, forceServer: true, mergeWithExisting: false);
      },
      child: CustomScrollView(
        controller: _scrollController,
        // Повышает плавность прокрутки на мобильных устройствах
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          _buildAppBar(config),
          if (_homeTabIndex == 0) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: HomePromoBanner.ads(
                  lang: config.language,
                  onTap: () => _onBottomNavTap(2),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        TranslationService.t('categories', config.language),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF172033),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => CategoriesHome.showAllCategoriesSheet(
                          context,
                          config.language,
                          selectedCategoryId: _selectedCategory,
                          onCategorySelected: (cat) => setState(() {
                            _selectedCategory = cat;
                            _selectedSubCategory = null;
                            _subCategoryCounts = {};
                            _categoryTotalCount = 0;
                            _pagingController.refresh();
                          }),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                TranslationService.t('all', config.language),
                                maxLines: 1,
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF2563EB),
                                ),
                              ),
                              const SizedBox(width: 3),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: Color(0xFF2563EB),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: CategoriesHome(
                embedded: false,
                monochromeBlue: true,
                selectedCategoryId: _selectedCategory,
                onCategorySelected: (cat) => setState(() {
                  _selectedCategory = cat;
                  _selectedSubCategory = null;
                  _subCategoryCounts = {};
                  _categoryTotalCount = 0;
                  _pagingController.refresh();
                }),
                onTaxiTap: () {},
              ),
            ),
            SliverToBoxAdapter(child: _buildSubCategoryStrip(config)),
            SliverToBoxAdapter(
              child: _sectionHeaderWithAll(
                TranslationService.t('new_ads', config.language),
                config.language,
                onAllTap: () {
                  if (_selectedCategory != 'Все' ||
                      _selectedSubCategory != null ||
                      _searchQuery.isNotEmpty) {
                    setState(() {
                      _selectedCategory = 'Все';
                      _selectedSubCategory = null;
                      _subCategoryCounts = {};
                      _categoryTotalCount = 0;
                      _searchQuery = '';
                      _searchController.clear();
                    });
                    _pagingController.refresh();
                  }
                },
              ),
            ),
            _buildAdsGrid(config),
            const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
          ] else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: HomePromoBanner.usefulNearby(
                  lang: config.language,
                  onTap: () => _openDirectorySubmit(config),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        TranslationService.t('categories', config.language),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF172033),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => UsefulNearbyScreen(
                              onSectionTap: (section) async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => DirectoryListScreen(
                                      section: section,
                                      initialCity: config.city,
                                    ),
                                  ),
                                );
                                if (mounted) {
                                  _loadDirectoryItems(
                                    config.city,
                                    forceRefresh: true,
                                  );
                                }
                              },
                              onAddTap: () => _openDirectorySubmit(config),
                              onSearchTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => DirectoryGlobalSearchScreen(
                                      initialCity: config.city,
                                      initialItems: _directoryItems.isNotEmpty
                                          ? _directoryItems
                                          : null,
                                    ),
                                  ),
                                );
                                if (mounted) {
                                  _loadDirectoryItems(
                                    config.city,
                                    forceRefresh: true,
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                TranslationService.t('all', config.language),
                                maxLines: 1,
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF2563EB),
                                ),
                              ),
                              const SizedBox(width: 3),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: Color(0xFF2563EB),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: UsefulNearbyHome(
                embedded: false,
                showHeader: false,
                monochromeBlue: true,
                singleLineTitles: true,
                onSectionTap: (section) async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DirectoryListScreen(
                        section: section,
                        initialCity: config.city,
                      ),
                    ),
                  );
                  if (mounted) {
                    _loadDirectoryItems(config.city, forceRefresh: true);
                  }
                },
                onAddTap: () => _openDirectorySubmit(config),
                onSearchTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DirectoryGlobalSearchScreen(
                        initialCity: config.city,
                        initialItems:
                            _directoryItems.isNotEmpty ? _directoryItems : null,
                      ),
                    ),
                  );
                  if (mounted) {
                    _loadDirectoryItems(config.city, forceRefresh: true);
                  }
                },
              ),
            ),
            SliverToBoxAdapter(
              child: PopularOrganizationsHome(
                items: _filteredDirectoryItems,
                isLoading: _directoryLoading && _directoryItems.isEmpty,
                error: _directoryError,
                isFiltering: _dirSearchQuery.trim().isNotEmpty,
                lang: config.language,
                isAdmin: _isAdmin,
                onViewsTap: _isAdmin
                    ? (item) => AdViewersSheet.showForDirectory(
                          context,
                          item: item,
                          lang: config.language,
                        )
                    : null,
                onRetry: () =>
                    _loadDirectoryItems(config.city, forceRefresh: true),
                onAddTap: () => _openDirectorySubmit(config),
                onViewAllTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DirectoryGlobalSearchScreen(
                        initialCity: config.city,
                        initialItems:
                            _directoryItems.isNotEmpty ? _directoryItems : null,
                      ),
                    ),
                  );
                  if (mounted) {
                    _loadDirectoryItems(config.city, forceRefresh: true);
                  }
                },
                onItemTap: (item) async {
                  final changed = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DirectoryDetailScreen(item: item),
                    ),
                  );
                  if (!mounted) return;
                  if (changed == true) {
                    _loadDirectoryItems(config.city, forceRefresh: true);
                  } else if (_isAdmin) {
                    final cachedViews =
                        DirectoryService.getCachedViews(item.id);
                    if (cachedViews != null && cachedViews > item.views) {
                      setState(() {
                        _directoryItems = _directoryItems
                            .map((e) => e.id == item.id
                                ? e.copyWith(views: cachedViews)
                                : e)
                            .toList();
                      });
                    }
                  }
                },
              ),
            ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
          ],
        ],
      ),
    );
  }

  Widget _buildAppBar(AppConfigProvider config) => SliverAppBar(
    floating: true,
    pinned: false,
    automaticallyImplyLeading: false,
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    titleSpacing: 16,
    title: Row(children: [
      Expanded(child: _citySelector(config)),
      _notifBell(config),
      const SizedBox(width: 8),
      _langToggle(config),
    ]),
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(114),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: _homeTabIndex == 0
                ? SearchBarHome(
                    controller: _searchController,
                    onChanged: (v) {
                      _searchDebounce?.cancel();
                      _searchDebounce =
                          Timer(const Duration(milliseconds: 400), () {
                        if (mounted) {
                          setState(() => _searchQuery = v);
                          _pagingController.refresh();
                        }
                      });
                    },
                    onMicTap: _listen,
                    onFilterTap: _showFilters,
                    onSubmitted: (v) {
                      _searchDebounce?.cancel();
                      if (mounted) {
                        setState(() => _searchQuery = v);
                        _pagingController.refresh();
                      }
                      FocusScope.of(context).unfocus();
                    },
                    onClear: () {
                      _searchDebounce?.cancel();
                      _searchController.clear();
                      if (mounted) {
                        setState(() => _searchQuery = '');
                        _pagingController.refresh();
                      }
                    },
                  )
                : SearchBarHome(
                    controller: _dirSearchController,
                    hintText: TranslationService.t(
                      'dir_search_services_hint',
                      config.language,
                    ),
                    onChanged: (v) {
                      setState(() => _dirSearchQuery = v);
                    },
                    onMicTap: _listenDirectory,
                    onFilterTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DirectoryGlobalSearchScreen(
                          initialCity: config.city,
                          initialQuery: _dirSearchQuery.trim(),
                          initialItems: _directoryItems.isNotEmpty
                              ? _directoryItems
                              : null,
                        ),
                      ),
                    ),
                    onSubmitted: (v) {
                      FocusScope.of(context).unfocus();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DirectoryGlobalSearchScreen(
                            initialCity: config.city,
                            initialQuery: v.trim(),
                            initialItems: _directoryItems.isNotEmpty
                                ? _directoryItems
                                : null,
                          ),
                        ),
                      );
                    },
                    onClear: () {
                      _dirSearchController.clear();
                      setState(() => _dirSearchQuery = '');
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: HomeTabSwitcher(
              selectedIndex: _homeTabIndex,
              lang: config.language,
              onChanged: (idx) => _onHomeTabChanged(idx, config),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildAdsGrid(AppConfigProvider config) {
    final screenWidth = MediaQuery.of(context).size.width;
    int crossAxisCount = 2;
    if (screenWidth >= 1200) {
      crossAxisCount = 6;
    } else if (screenWidth >= 900) {
      crossAxisCount = 4;
    } else if (screenWidth >= 600) {
      crossAxisCount = 3;
    }

    // Высота ячейки — не константный childAspectRatio (он "плыл" при смене
    // crossAxisCount на широких экранах), а честный расчёт от реальной
    // ширины карточки: превью 4:5 + информационный блок под ним. Совпадает
    // с тем, как ProductCard сам считает высоту превью через LayoutBuilder.
    const double gridHorizontalPadding = 12 * 2;
    const double crossAxisSpacing = 10;
    // 3 строки (цена/название/локация·время) + паддинг 9+9
    const double infoBlockHeight = 92;
    final cellWidth = (screenWidth - gridHorizontalPadding - crossAxisSpacing * (crossAxisCount - 1)) / crossAxisCount;
    final mainAxisExtent = cellWidth * 0.80 + infoBlockHeight;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: PagedSliverGrid<DocumentSnapshot?, AdModel>(
        pagingController: _pagingController,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: 10,
          crossAxisSpacing: crossAxisSpacing,
          mainAxisExtent: mainAxisExtent,
        ),
        builderDelegate: PagedChildBuilderDelegate<AdModel>(
          itemBuilder: (context, item, index) => ProductCard(
            ad: item,
            heroPrefix: 'home_',
            onTap: () => _showDetails(item),
            isFavorite: config.isFavorite(item.id),
            onToggleFavorite: () => config.toggleFavorite(item.id),
            isAdmin: _isAdmin,
            onViewsTap: _isAdmin
                ? () => AdViewersSheet.show(context, ad: item, lang: config.language)
                : null,
          ),
          firstPageProgressIndicatorBuilder: (_) => Column(
            children: List.generate(3, (index) => const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(child: ProductCardSkeleton()),
                  SizedBox(width: 10),
                  Expanded(child: ProductCardSkeleton()),
                ],
              ),
            )),
          ),
          newPageProgressIndicatorBuilder: (_) => const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: CircularProgressIndicator(),
            ),
          ),
          noItemsFoundIndicatorBuilder: (_) => Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.search_off_rounded, size: 80, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  Text(
                    TranslationService.t('nothing_found', config.language),
                    style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    TranslationService.t('try_changing_filters', config.language),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(color: Colors.grey[400]),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _selectedCategory = 'Все';
                        _selectedSubCategory = null;
                        _subCategoryCounts = {};
                        _categoryTotalCount = 0;
                        _searchQuery = '';
                        _searchController.clear();
                      });
                      Provider.of<AppConfigProvider>(context, listen: false).setCity('Все');
                      _initRealtimeAdsListener();
                      _pagingController.refresh();
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      TranslationService.t('reset_and_refresh', config.language),
                      style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2864E8),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      elevation: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          firstPageErrorIndicatorBuilder: (context) => _errorWidget(config),
          newPageErrorIndicatorBuilder: (context) => _errorWidget(config),
        ),
      ),
    );
  }

  void _updateSubCategoryCounts(List<AdModel> ads, {required bool reset}) {
    if (_selectedCategory == 'Все') {
      if (_subCategoryCounts.isNotEmpty || _categoryTotalCount != 0) {
        if (mounted) {
          setState(() {
            _subCategoryCounts = {};
            _categoryTotalCount = 0;
          });
        }
      }
      return;
    }

    final Map<String, int> nextCounts = reset ? {} : Map<String, int>.from(_subCategoryCounts);
    final int nextTotal = reset ? ads.length : (_categoryTotalCount + ads.length);
    for (final ad in ads) {
      final sub = ad.extraFields?['subCategory']?.toString();
      if (sub != null && sub.isNotEmpty) {
        nextCounts[sub] = (nextCounts[sub] ?? 0) + 1;
      }
    }

    if (mounted &&
        (nextTotal != _categoryTotalCount || !mapEquals(nextCounts, _subCategoryCounts))) {
      setState(() {
        _subCategoryCounts = nextCounts;
        _categoryTotalCount = nextTotal;
      });
    }
  }

  Widget _buildSubCategoryStrip(AppConfigProvider config) {
    if (_selectedCategory == 'Все') return const SizedBox.shrink();
    final cat = CategoryData.findCategory(_selectedCategory);
    final subs = cat?.subCategories;
    if (subs == null || subs.isEmpty) return const SizedBox.shrink();

    // Показываем только подкатегории, в которых реально есть объявления —
    // без "пустых полок" на старте.
    final activeSubs = subs.where((s) => (_subCategoryCounts[s.id] ?? 0) > 0).toList();
    if (activeSubs.isEmpty) return const SizedBox.shrink();

    final lang = config.language;
    return Container(
      height: 44,
      margin: const EdgeInsets.only(top: 12),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: activeSubs.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final bool isAllChip = index == 0;
          final SubCategoryModel? sub = isAllChip ? null : activeSubs[index - 1];
          final bool isSelected = isAllChip
              ? _selectedSubCategory == null
              : _selectedSubCategory == sub!.id;
          final String label = isAllChip
              ? '${TranslationService.t('all', lang)} ($_categoryTotalCount)'
              : '${CategoryData.getSubCategoryName(sub!, lang)} (${_subCategoryCounts[sub.id]})';

          return GestureDetector(
            onTap: () {
              final nextSub = isAllChip ? null : (isSelected ? null : sub!.id);
              if (nextSub == _selectedSubCategory) return;
              setState(() {
                _selectedSubCategory = nextSub;
                _pagingController.refresh();
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF2864E8) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? const Color(0xFF2864E8) : const Color(0xFFE4E9F2),
                ),
              ),
              child: Center(
                child: Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected ? Colors.white : const Color(0xFF172033),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _errorWidget(AppConfigProvider config) => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          const Icon(Icons.error_outline, color: Colors.red),
          const SizedBox(height: 8),
          Text(TranslationService.t('error_loading_ads', config.language)),
          TextButton(
            onPressed: () => _pagingController.refresh(),
            child: Text(TranslationService.t('try_again', config.language)),
          ),
        ],
      ),
    ),
  );

  void _showFilters() {
    final config = Provider.of<AppConfigProvider>(context, listen: false);
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (context) => HomeFilterSheet(
        currentSort: _sortBy, minPrice: _minPrice, maxPrice: _maxPrice, condition: _selectedCondition, city: config.city == 'Все' ? null : config.city,
        onApply: (sort, min, max, cond, city) {
          setState(() { 
            _sortBy = sort; _minPrice = min; _maxPrice = max; _selectedCondition = cond; 
          });
          config.setCity(city ?? 'Все');
          _initRealtimeAdsListener();
          _pagingController.refresh();
          Navigator.pop(context);
        },
      ),
    );
  }

  // --- UI Helpers ---
  Widget _citySelector(AppConfigProvider config) => GestureDetector(
    onTap: () => _showLocationDialog(config),
    behavior: HitTestBehavior.opaque,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.location_on_rounded, color: Color(0xFF2563EB), size: 20),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            config.city == 'Все' ? TranslationService.t('all_cities', config.language) : config.city,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF172033),
            ),
          ),
        ),
        const Icon(Icons.arrow_drop_down_rounded, size: 20, color: Color(0xFF172033)),
      ],
    ),
  );

  void _showLocationDialog(AppConfigProvider config) {
    // Плоский алфавитный список без скрытых вложенных районов — тот же
    // пикер, что и при размещении объявления (LocationSelector), вместо
    // прежней ручной drill-down навигации по KazakhstanLocations.hierarchy.
    LocationSelector.showLocationPicker(
      context,
      lang: config.language,
      selectedLocation: config.city,
      displayCities: ['Все', ...KazakhstanLocations.getAllLocations()],
      itemLabelBuilder: (item) => item == 'Все' ? TranslationService.t('all_cities', config.language) : item,
      onLocationSelected: (city) {
        config.setCity(city);
        _initRealtimeAdsListener();
        _pagingController.refresh();
        if (_directoryLoaded || _homeTabIndex == 1) {
          _loadDirectoryItems(city);
        }
      },
    );
  }

  Widget _langToggle(AppConfigProvider config) => GestureDetector(
    onTap: () {
      showModalBottomSheet(
        context: context,
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        builder: (ctx) {
          final sheetTheme = Theme.of(ctx);
          return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)))),
              const SizedBox(height: 24),
              Text(TranslationService.t('chooseLangTitle', config.language), style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w700, color: sheetTheme.colorScheme.onSurface)),
              const SizedBox(height: 20),
              ...['Русский', 'Қазақша', 'Уйғурчә'].map((l) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    config.setLanguage(l);
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: config.language == l ? sheetTheme.colorScheme.primary.withValues(alpha: 0.04) : sheetTheme.colorScheme.surface,
                      border: Border.all(
                        color: config.language == l ? sheetTheme.colorScheme.primary.withValues(alpha: 0.3) : sheetTheme.colorScheme.outline,
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Row(
                      children: [
                        Text(
                          l, 
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: config.language == l ? FontWeight.w700 : FontWeight.w600, 
                            color: config.language == l ? sheetTheme.colorScheme.primary : sheetTheme.colorScheme.onSurface
                          )
                        ),
                        const Spacer(),
                        if (config.language == l)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Color(0xFF2864E8),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.check_rounded, color: Colors.white, size: 14),
                          )
                        else
                          Container(
                            width: 22, height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              )),
              const SizedBox(height: 16),
            ],
          ),
        );},
      );
    }, 
    child: Container(
      height: 40,
      constraints: const BoxConstraints(minWidth: 44),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE4E9F2)),
      ),
      child: Text(
        config.language.substring(0, 3).toUpperCase(),
        style: GoogleFonts.inter(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF172033),
        ),
      ),
    ),
  );

  Widget _notifBell(AppConfigProvider config) {
    return StreamBuilder<int>(
      stream: _unreadNotificationsStream,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => NotificationsScreen(lang: config.language),
              ),
            ),
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE4E9F2)),
              ),
              child: Badge(
                label: Text(count > 99 ? '99+' : '$count'),
                isLabelVisible: count > 0,
                backgroundColor: const Color(0xFF2563EB),
                textColor: Colors.white,
                child: const Icon(
                  Icons.notifications_none_rounded,
                  size: 21,
                  color: Color(0xFF172033),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
  Widget _sectionHeaderWithAll(
    String title,
    String lang, {
    required VoidCallback onAllTap,
  }) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: GoogleFonts.inter(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF172033),
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onAllTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        TranslationService.t('all', lang),
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF2563EB),
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: Color(0xFF2563EB),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
  
  Future<void> _openDirectorySubmit(AppConfigProvider config) async {
    if (UserService.currentUid == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('dir_auth_required', config.language),
      );
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DirectorySubmitScreen(
          initialCity: config.city,
          isAdminMode: _isAdmin,
        ),
      ),
    );
    if (mounted && _directoryLoaded) {
      _loadDirectoryItems(config.city, forceRefresh: true);
    }
  }
  void _showDetails(AdModel ad) {
    final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailsScreen(ad: ad, lang: lang, onReport: (_){}, heroPrefix: 'home_')));
  }

  void _listen() async {
    final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => VoiceSearchBottomSheet(
        speech: _speech,
        lang: lang,
      ),
    );

    if (result != null && result.trim().isNotEmpty && mounted) {
      setState(() {
        _searchController.text = result;
        _searchQuery = result;
      });
      _searchDebounce?.cancel();
      _pagingController.refresh();
    }
  }

  void _listenDirectory() async {
    final config = Provider.of<AppConfigProvider>(context, listen: false);
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => VoiceSearchBottomSheet(
        speech: _speech,
        lang: config.language,
      ),
    );

    if (result != null && result.trim().isNotEmpty && mounted) {
      final trimmed = result.trim();
      setState(() {
        _dirSearchController.text = trimmed;
        _dirSearchQuery = trimmed;
      });
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DirectoryGlobalSearchScreen(
            initialCity: config.city,
            initialQuery: trimmed,
            initialItems: _directoryItems.isNotEmpty ? _directoryItems : null,
          ),
        ),
      );
    }
  }

  // ignore: unused_element
  Widget _buildRecs(AppConfigProvider config) => StreamBuilder<List<AdModel>>(
    stream: AdService.getRecommendationsStream(),
    builder: (context, snapshot) {
      final ads = snapshot.data ?? [];
      if (ads.isEmpty) return const SizedBox.shrink();
      return SizedBox(height: 240, child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16), scrollDirection: Axis.horizontal, 
        itemCount: ads.length, itemBuilder: (context, i) => Padding(padding: const EdgeInsets.only(right: 12), child: ProductCard(
          ad: ads[i], heroPrefix: 'recs_', width: 180, 
          onTap: () => _showDetails(ads[i]),
          isFavorite: config.isFavorite(ads[i].id),
          onToggleFavorite: () => config.toggleFavorite(ads[i].id),
          isAdmin: _isAdmin,
          onViewsTap: _isAdmin
              ? () => AdViewersSheet.show(context, ad: ads[i], lang: config.language)
              : null,
        ))));
    }
  );

  Future<void> _onBottomNavTap(int i) async {
    if (i == 2) {
      final config = Provider.of<AppConfigProvider>(context, listen: false);
      // Гость раньше проходил весь экран публикации (фото, видео, цена,
      // описание) и только на "Опубликовать" получал необработанное
      // исключение с русским текстом — AdService.uploadAndPublishAd
      // требует авторизованного пользователя. Гейт здесь, на входе,
      // как уже сделано для избранного/чата/звонка.
      if (UserService.currentUid == null) {
        await AuthGateBottomSheet.show(
          context,
          message: TranslationService.t('auth_post_ad_prompt', config.language),
        );
        return;
      }
      await Navigator.push(context, MaterialPageRoute(builder: (_) => PostAdScreen(lang: config.language)));
      if (mounted) {
        _revalidateFeed();
      }
    } else if (i == 4) {
      final config = Provider.of<AppConfigProvider>(context, listen: false);
      await Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(
        allAds: const [],
        favoriteAds: const [],
        onDeleteAd: (_){},
        onApproveAd: (_){},
        onUpdateAd: (_,__){},
        onUpdateProfile: (a,b,c,d,e){},
        currentName: _cachedUser?.name ?? TranslationService.t('guest', config.language),
        isBioEnabled: false,
        accType: _cachedUser?.accountType ?? 'user',
        lang: config.language,
        onToggleFavorite: (id) => config.toggleFavorite(id),
        onShowProductDetails: _showDetails,
        currentTheme: 'Light',
        themes: AppTheme.homeThemes,
        onThemeChanged: (t){},
        isGuest: _cachedUser == null,
        isVerified: _cachedUser?.isVerified ?? false,
      )));
      if (mounted) {
        _revalidateFeed();
      }
    } else {
      final prevIndex = _currentIndex;
      setState(() => _currentIndex = i);
      if (i == 0 && prevIndex != 0) {
        _revalidateFeed();
      }
    }
  }

  Widget _buildNavTabItem({
    required int index,
    required int activeIndex,
    required IconData activeIcon,
    required IconData inactiveIcon,
    required String label,
    Widget? customIcon,
  }) {
    final isSelected = activeIndex == index;
    const activeColor = Color(0xFF2864E8);
    const inactiveColor = Color(0xFF667085);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _onBottomNavTap(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              customIcon ??
                  Icon(
                    isSelected ? activeIcon : inactiveIcon,
                    size: 23,
                    color: isSelected ? activeColor : inactiveColor,
                  ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected ? activeColor : inactiveColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    // ✅ Используем кэш вместо StreamBuilder — нет постоянного Firestore listener-а в BottomNav
    final isAdmin = _isAdmin;
    final config = Provider.of<AppConfigProvider>(context);
    final lang = config.language;
    final activeIndex = _currentIndex > 4 && !isAdmin ? 0 : (_currentIndex > 5 ? 0 : _currentIndex);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF172033).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          child: SizedBox(
            height: 60,
            child: Row(
            children: [
              _buildNavTabItem(
                index: 0,
                activeIndex: activeIndex,
                activeIcon: Icons.home_rounded,
                inactiveIcon: Icons.home_outlined,
                label: TranslationService.t('home', lang),
              ),
              _buildNavTabItem(
                index: 1,
                activeIndex: activeIndex,
                activeIcon: Icons.chat_bubble_rounded,
                inactiveIcon: Icons.chat_bubble_outline_rounded,
                label: TranslationService.t('chats', lang),
                customIcon: StreamBuilder<int>(
                  stream: _unreadMessagesStream,
                  builder: (context, snapshot) {
                    final count = snapshot.data ?? 0;
                    final isSelected = activeIndex == 1;
                    return Badge(
                      label: Text(count > 99 ? '99+' : '$count'),
                      isLabelVisible: count > 0,
                      backgroundColor: Colors.red,
                      textColor: Colors.white,
                      child: Icon(
                        isSelected
                            ? Icons.chat_bubble_rounded
                            : Icons.chat_bubble_outline_rounded,
                        size: 22,
                        color: isSelected
                            ? const Color(0xFF2864E8)
                            : const Color(0xFF667085),
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: Center(
                  heightFactor: 1,
                  child: GestureDetector(
                    onTap: () => _onBottomNavTap(2),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2864E8),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2864E8).withValues(alpha: 0.30),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        size: 28,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              _buildNavTabItem(
                index: 3,
                activeIndex: activeIndex,
                activeIcon: Icons.favorite_rounded,
                inactiveIcon: Icons.favorite_border_rounded,
                label: TranslationService.t('favorites', lang),
              ),
              _buildNavTabItem(
                index: 4,
                activeIndex: activeIndex,
                activeIcon: Icons.person_rounded,
                inactiveIcon: Icons.person_outline_rounded,
                label: TranslationService.t('profile', lang),
              ),
              if (isAdmin)
                _buildNavTabItem(
                  index: 5,
                  activeIndex: activeIndex,
                  activeIcon: Icons.admin_panel_settings_rounded,
                  inactiveIcon: Icons.admin_panel_settings_outlined,
                  label: TranslationService.t('acc_admin', lang),
                ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

// Заглушка для скелетона
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});
  @override
  Widget build(BuildContext context) {
    final skelTheme = Theme.of(context);
    return Shimmer.fromColors(
      baseColor: skelTheme.colorScheme.onSurface.withValues(alpha: 0.15),
      highlightColor: skelTheme.colorScheme.onSurface.withValues(alpha: 0.05),
      child: Container(
        decoration: BoxDecoration(
          color: skelTheme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        margin: const EdgeInsets.only(bottom: 12),
        height: 235,
      ),
    );
  }
}