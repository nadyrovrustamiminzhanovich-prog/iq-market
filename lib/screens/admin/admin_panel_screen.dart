import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

import 'package:provider/provider.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:iqmarket/screens/product_details_screen.dart';
import 'package:iqmarket/screens/admin/admin_ads_screen.dart';
import 'package:iqmarket/screens/admin/admin_users_screen.dart';
import 'package:iqmarket/screens/admin/admin_user_card_screen.dart';
import 'package:iqmarket/screens/admin/admin_notifications_screen.dart';
import 'package:iqmarket/screens/admin/admin_reports_screen.dart';
import 'package:iqmarket/screens/admin/admin_dashboard_screen.dart';
import 'package:iqmarket/screens/admin/admin_taxi_screen.dart';
import 'package:iqmarket/screens/admin/admin_app_version_screen.dart';
import 'package:iqmarket/screens/admin/admin_directory_screen.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/services/ad_service.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription? _reportsSub;
  StreamSubscription? _adsSub;
  StreamSubscription? _usersSub;
  StreamSubscription? _directorySub;
  StreamSubscription? _latestAdsSub;

  int _pendingAdsCount = 0;
  int _pendingDirectoryCount = 0;
  int _reportsCount = 0;

  // Cached aggregate ad counts (loaded in initState / refresh)
  int _totalAdsCount = 0;
  int _activeAdsCount = 0;
  int _adsTodayCount = 0;
  int _rejectedAdsCount = 0;

  // Live user insights from _usersSub
  int _totalUsersCount = 0;
  int _onlineUsersCount = 0;
  int _newUsersTodayCount = 0;
  int _newUsersWeekCount = 0;
  int _verifiedUsersCount = 0;
  int _bannedUsersCount = 0;
  List<UserModel> _recentUsers = [];

  bool _isInitialReports = true;
  bool _isInitialAds = true;
  bool _isInitialUsers = true;
  bool _isInitialDirectory = true;
  bool _isInitialLatestAd = true;
  String? _lastSeenAdId;

  // Banner notification state
  String? _bannerTitle;
  String? _bannerBody;
  VoidCallback? _bannerOnTap;
  bool _showBanner = false;
  Timer? _bannerTimer;

  void _initAudio() async {
    try {
      await _audioPlayer.setAudioContext(AudioContext(
        android: AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.assistanceSonification,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
        ),
      ));
    } catch (e) {
      debugPrint('Error setting audio context: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    AdService.runGlobalCleanupIfNeeded();
    _initAudio();
    _setupRealtimeListeners();
    _loadAggregateCounts();
  }

  @override
  void dispose() {
    _reportsSub?.cancel();
    _adsSub?.cancel();
    _usersSub?.cancel();
    _directorySub?.cancel();
    _latestAdsSub?.cancel();
    _audioPlayer.dispose();
    _bannerTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAggregateCounts() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final adsRef = FirebaseFirestore.instance.collection('ads');

    Future<int> safeCount(AggregateQuery query) async {
      try {
        final res = await query.get();
        return res.count ?? 0;
      } catch (e) {
        debugPrint('[AdminPanel] Aggregate count error: $e');
        return 0;
      }
    }

    final results = await Future.wait([
      safeCount(adsRef.count()),
      safeCount(adsRef.where('active', isEqualTo: true).where('status', isEqualTo: 'active').count()),
      safeCount(adsRef.where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart)).count()),
      safeCount(adsRef.where('status', isEqualTo: 'rejected').count()),
      DirectoryService.getPendingCount(),
    ]);

    if (mounted) {
      setState(() {
        _totalAdsCount = results[0];
        _activeAdsCount = results[1];
        _adsTodayCount = results[2];
        _rejectedAdsCount = results[3];
        _pendingDirectoryCount = results[4];
      });
    }
  }

  void _showNotificationBanner({
    required String title,
    required String body,
    required VoidCallback onTap,
  }) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/admin_alert.wav');
      if (!await file.exists()) {
        final sampleRate = 22050;
        final durationMs = 250;
        final totalSamples = (sampleRate * durationMs / 1000).toInt();
        final bytesPerSample = 2;
        final subChunk2Size = totalSamples * bytesPerSample;
        final chunkSize = 36 + subChunk2Size;

        final header = ByteData(44);
        header.setUint8(0, 0x52); header.setUint8(1, 0x49); header.setUint8(2, 0x46); header.setUint8(3, 0x46);
        header.setUint32(4, chunkSize, Endian.little);
        header.setUint8(8, 0x57); header.setUint8(9, 0x41); header.setUint8(10, 0x56); header.setUint8(11, 0x45);
        header.setUint8(12, 0x66); header.setUint8(13, 0x6d); header.setUint8(14, 0x74); header.setUint8(15, 0x20);
        header.setUint32(16, 16, Endian.little);
        header.setUint16(20, 1, Endian.little);
        header.setUint16(22, 1, Endian.little);
        header.setUint32(24, sampleRate, Endian.little);
        header.setUint32(28, sampleRate * bytesPerSample, Endian.little);
        header.setUint16(32, bytesPerSample, Endian.little);
        header.setUint16(34, 16, Endian.little);
        header.setUint8(36, 0x64); header.setUint8(37, 0x61); header.setUint8(38, 0x74); header.setUint8(39, 0x61);
        header.setUint32(40, subChunk2Size, Endian.little);

        final data = Int16List(totalSamples);
        final firstBeepEnd = (sampleRate * 80 / 1000).toInt();
        final pauseEnd = (sampleRate * 110 / 1000).toInt();

        for (int i = 0; i < totalSamples; i++) {
          if (i < firstBeepEnd) {
            final t = i / sampleRate;
            final envelope = math.pow((firstBeepEnd - i) / firstBeepEnd, 1.5);
            data[i] = (math.sin(2 * math.pi * 987.77 * t) * 32767 * 0.25 * envelope).toInt();
          } else if (i < pauseEnd) {
            data[i] = 0;
          } else {
            final t = (i - pauseEnd) / sampleRate;
            final secondBeepLen = totalSamples - pauseEnd;
            final envelope = math.pow((totalSamples - i) / secondBeepLen, 2.0);
            data[i] = (math.sin(2 * math.pi * 1318.51 * t) * 32767 * 0.25 * envelope).toInt();
          }
        }

        final buffer = BytesBuilder();
        buffer.add(header.buffer.asUint8List());
        buffer.add(data.buffer.asUint8List());
        await file.writeAsBytes(buffer.toBytes());
      }

      await _audioPlayer.stop();
      await _audioPlayer.play(DeviceFileSource(file.path));
    } catch (e) {
      debugPrint('Audio play error: $e');
    }

    _bannerTimer?.cancel();
    if (mounted) {
      setState(() {
        _bannerTitle = title;
        _bannerBody = body;
        _bannerOnTap = onTap;
        _showBanner = true;
      });
    }

    _bannerTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() {
          _showBanner = false;
        });
      }
    });
  }

  Future<void> _refreshAdminData() async {
    AdService.runGlobalCleanupIfNeeded();
    try {
      final reportsSnap = await FirebaseFirestore.instance.collection('reports').get();
      final unreadCount = reportsSnap.docs.where((doc) {
        final data = doc.data();
        final isRead = data['isRead'] == true || data['read'] == true;
        final isResolved = data['status'] == 'resolved' || data['status'] == 'dismissed' || data['resolved'] == true;
        return !isRead && !isResolved;
      }).length;

      final pendingAdsSnap = await FirebaseFirestore.instance
          .collection('ads')
          .where('status', isEqualTo: 'pending')
          .count()
          .get();

      await _loadAggregateCounts();

      if (mounted) {
        setState(() {
          _reportsCount = unreadCount;
          _pendingAdsCount = pendingAdsSnap.count ?? 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Данные админ-панели успешно обновлены! 🔄'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error refreshing admin data: $e');
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    final al = a.toLocal();
    final bl = b.toLocal();
    return al.year == bl.year && al.month == bl.month && al.day == bl.day;
  }

  bool _isWithinDuration(UserModel user, Duration window) {
    if (!user.hasRegistrationDate) return false;
    final diff = DateTime.now().difference(user.registrationDate.toLocal());
    return !diff.isNegative && diff <= window;
  }

  void _setupRealtimeListeners() {
    // 1. Listen to Unread Reports
    _reportsSub = FirebaseFirestore.instance.collection('reports').snapshots().listen((snapshot) {
      if (!mounted) return;

      final unreadCount = snapshot.docs.where((doc) {
        final data = doc.data();
        final isRead = data['isRead'] == true || data['read'] == true;
        final isResolved = data['status'] == 'resolved' || data['status'] == 'dismissed' || data['resolved'] == true;
        return !isRead && !isResolved;
      }).length;

      if (_isInitialReports) {
        setState(() {
          _reportsCount = unreadCount;
          _isInitialReports = false;
        });
        return;
      }

      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data();
          if (data?['isRead'] != true && data?['read'] != true) {
            final title = data?['adTitle'] ?? data?['reportedUserName'] ?? 'Жалоба';
            final type = data?['type'] ?? 'другое';

            _showNotificationBanner(
              title: '⚠️ Новая жалоба!',
              body: '$title ($type)',
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminReportsScreen())).then((_) => _refreshAdminData());
              },
            );
          }
        }
      }

      setState(() {
        _reportsCount = unreadCount;
      });
    });

    // 2. Listen to Pending Ads
    _adsSub = FirebaseFirestore.instance.collection('ads').where('status', isEqualTo: 'pending').snapshots().listen((snapshot) {
      if (!mounted) return;

      final count = snapshot.docs.length;

      if (_isInitialAds) {
        setState(() {
          _pendingAdsCount = count;
          _isInitialAds = false;
        });
        return;
      }

      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data();
          final title = data?['title'] ?? 'Новое объявление';

          _showNotificationBanner(
            title: '📦 Новое объявление на модерации!',
            body: title,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (c) => const AdminAdsScreen(initialTabIndex: 1)),
              ).then((_) => _refreshAdminData());
            },
          );
        }
      }

      setState(() {
        _pendingAdsCount = count;
      });
    });

    // 3. Listen to Users (computes queue by registration date + live metrics)
    _usersSub = FirebaseFirestore.instance.collection('users').snapshots().listen((snapshot) {
      if (!mounted) return;

      final now = DateTime.now();
      final parsedUsers = snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data(), doc.id))
          .toList()
        ..sort((a, b) => b.effectiveRegistrationDate.compareTo(a.effectiveRegistrationDate));

      final int onlineCount = parsedUsers.where((u) => u.isOnline).length;
      final int todayCount = parsedUsers
          .where((u) => u.hasRegistrationDate && _isSameDay(u.registrationDate, now))
          .length;
      final int weekCount = parsedUsers
          .where((u) => _isWithinDuration(u, const Duration(days: 7)))
          .length;
      final int verifiedCount = parsedUsers.where((u) => u.isVerified).length;
      final int bannedCount = parsedUsers.where((u) => u.status == 'banned').length;
      final List<UserModel> topRecent = parsedUsers.take(5).toList();

      if (!_isInitialUsers) {
        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final data = change.doc.data();
            if (data != null) {
              final user = UserModel.fromMap(data, change.doc.id);
              final detail = user.displayContact.isNotEmpty ? ' • ${user.displayContact}' : '';
              _showNotificationBanner(
                title: '👤 Новый пользователь!',
                body: '${user.name}$detail',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (c) => AdminUserCardScreen(uid: user.uid)),
                  ).then((_) => _refreshAdminData());
                },
              );
            }
          }
        }
      }

      setState(() {
        _isInitialUsers = false;
        _totalUsersCount = parsedUsers.length;
        _onlineUsersCount = onlineCount;
        _newUsersTodayCount = todayCount;
        _newUsersWeekCount = weekCount;
        _verifiedUsersCount = verifiedCount;
        _bannedUsersCount = bannedCount;
        _recentUsers = topRecent;
      });
    });

    // 4. Listen to Pending Directory Submissions
    _directorySub = FirebaseFirestore.instance
        .collection('directory_items')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;
      final count = snapshot.docs.length;

      if (_isInitialDirectory) {
        setState(() {
          _pendingDirectoryCount = count;
          _isInitialDirectory = false;
        });
        return;
      }

      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data();
          final title = (data?['title'] ?? 'Новая карточка').toString();
          final sub = (data?['subCategory'] ?? '').toString();
          _showNotificationBanner(
            title: '📒 Новая заявка в Справочник!',
            body: sub.isNotEmpty ? '$title ($sub)' : title,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (c) => const AdminDirectoryScreen()),
              ).then((_) => _refreshAdminData());
            },
          );
        }
      }

      setState(() {
        _pendingDirectoryCount = count;
      });
    });

    // 5. Listen to Newly Published Active Ads
    _latestAdsSub = FirebaseFirestore.instance
        .collection('ads')
        .orderBy('timestamp', descending: true)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;

      if (_isInitialLatestAd) {
        _lastSeenAdId =
            snapshot.docs.isNotEmpty ? snapshot.docs.first.id : null;
        _isInitialLatestAd = false;
        return;
      }

      if (snapshot.docs.isEmpty) return;
      final latestDoc = snapshot.docs.first;
      if (latestDoc.id == _lastSeenAdId) return;
      _lastSeenAdId = latestDoc.id;

      _loadAggregateCounts();

      final data = latestDoc.data();
      if (data['status'] == 'pending') return; // уже оповещено через _adsSub

      final title = (data['title'] ?? 'Новое объявление').toString();
      final priceNum = (data['price'] is num) ? (data['price'] as num).toInt() : 0;
      final body = priceNum > 0 ? '$title • $priceNum ₸' : title;

      _showNotificationBanner(
        title: '🆕 Новое объявление!',
        body: body,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (c) => const AdminAdsScreen(initialTabIndex: 0),
            ),
          ).then((_) => _refreshAdminData());
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'IQ УПРАВЛЕНИЕ',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w900,
            fontSize: 17,
            color: const Color(0xFF0F172A),
            letterSpacing: 0.8,
          ),
        ),
        centerTitle: true,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF0F172A), size: 20),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        actions: [
          IconButton(
            icon: Icon(PhosphorIcons.arrowsClockwise(PhosphorIconsStyle.bold), color: const Color(0xFF0F172A), size: 21),
            onPressed: _refreshAdminData,
            tooltip: 'Обновить данные',
          ),
          IconButton(
            icon: Icon(PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold), color: const Color(0xFF0F172A), size: 21),
            onPressed: _showGlobalSearchDialog,
            tooltip: 'Глобальный поиск',
          ),
          IconButton(
            icon: Icon(PhosphorIcons.broom(PhosphorIconsStyle.bold), color: const Color(0xFF0F172A), size: 21),
            onPressed: () {
              AdService.runGlobalCleanupIfNeeded();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Проверка и чистка архива выполнена! 🧹'), behavior: SnackBarBehavior.floating),
              );
            },
            tooltip: 'Очистка архива',
          ),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _refreshAdminData,
            color: const Color(0xFF2563EB),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  if (_pendingAdsCount > 0 || _reportsCount > 0) ...[
                    const SizedBox(height: 16),
                    _buildUrgentActions(),
                  ],
                  const SizedBox(height: 18),

                  // 📊 2x2 Primary KPI Cards
                  Row(
                    children: [
                      _buildQuickStat(
                        label: 'ОБЪЯВЛЕНИЯ',
                        value: '$_totalAdsCount',
                        subtitle: '+$_adsTodayCount сегодня • $_activeAdsCount акт.',
                        icon: PhosphorIcons.package(),
                        color: const Color(0xFF4A80F0),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (c) => const AdminAdsScreen()),
                        ).then((_) => _refreshAdminData()),
                      ),
                      const SizedBox(width: 12),
                      _buildQuickStat(
                        label: 'ПОЛЬЗОВАТЕЛИ',
                        value: '$_totalUsersCount',
                        subtitle: '+$_newUsersTodayCount сегодня • $_onlineUsersCount онлайн',
                        icon: PhosphorIcons.usersThree(),
                        color: const Color(0xFF8B5CF6),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (c) => const AdminUsersScreen()),
                        ).then((_) => _refreshAdminData()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildQuickStat(
                        label: 'НА ПРОВЕРКЕ',
                        value: '$_pendingAdsCount',
                        subtitle: '$_rejectedAdsCount отклонено',
                        icon: PhosphorIcons.shieldCheck(),
                        color: Colors.orange,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (c) => const AdminAdsScreen(initialTabIndex: 1)),
                        ).then((_) => _refreshAdminData()),
                      ),
                      const SizedBox(width: 12),
                      _buildQuickStat(
                        label: 'ЖАЛОБЫ',
                        value: '$_reportsCount',
                        subtitle: _reportsCount > 0 ? 'Требуют разбора' : 'Все разобраны',
                        icon: PhosphorIcons.warningCircle(),
                        color: Colors.redAccent,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (c) => const AdminReportsScreen()),
                        ).then((_) => _refreshAdminData()),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),
                  // Secondary User Insights Row
                  Row(
                    children: [
                      _buildMiniInsightPill(
                        label: 'Новых 7д',
                        value: '+$_newUsersWeekCount',
                        color: const Color(0xFF0EA5E9),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (c) => const AdminUsersScreen(initialFilter: 'new7d')),
                        ).then((_) => _refreshAdminData()),
                      ),
                      const SizedBox(width: 8),
                      _buildMiniInsightPill(
                        label: 'Верифиц.',
                        value: '$_verifiedUsersCount',
                        color: const Color(0xFF10B981),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (c) => const AdminUsersScreen(initialFilter: 'verified')),
                        ).then((_) => _refreshAdminData()),
                      ),
                      const SizedBox(width: 8),
                      _buildMiniInsightPill(
                        label: 'В бане',
                        value: '$_bannedUsersCount',
                        color: Colors.redAccent,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (c) => const AdminUsersScreen(initialFilter: 'banned')),
                        ).then((_) => _refreshAdminData()),
                      ),
                    ],
                  ),

                  const SizedBox(height: 26),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildSectionHeader('НОВЫЕ ПОЛЬЗОВАТЕЛИ (ПО ОЧЕРЕДИ)'),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (c) => const AdminUsersScreen()),
                        ).then((_) => _refreshAdminData()),
                        child: Text(
                          'Все ($_totalUsersCount) →',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF4A80F0),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildRecentUsersQueue(),

                  const SizedBox(height: 26),
                  _buildSectionHeader('ИНСТРУМЕНТЫ АДМИНИСТРИРОВАНИЯ'),
                  const SizedBox(height: 12),

                  // Сетка инструментов 2x3
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.08,
                    children: [
                      _buildToolCard(
                        context,
                        'Аналитика',
                        'Графики и города',
                        PhosphorIcons.chartPieSlice(),
                        Colors.teal,
                        () => Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminDashboardScreen())),
                      ),
                      _buildToolCard(
                        context,
                        'Все объявления',
                        'Модерация и архив',
                        PhosphorIcons.shieldCheck(),
                        Colors.orange,
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (c) => AdminAdsScreen(initialTabIndex: _pendingAdsCount > 0 ? 1 : 0),
                          ),
                        ).then((_) => _refreshAdminData()),
                        badgeCount: _pendingAdsCount,
                      ),
                      _buildToolCard(
                        context,
                        'Пользователи',
                        'Очередь и роли',
                        PhosphorIcons.userList(),
                        Colors.indigo,
                        () => Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminUsersScreen())).then((_) => _refreshAdminData()),
                      ),
                      _buildToolCard(
                        context,
                        'Такси',
                        'Заказы и поездки',
                        PhosphorIcons.taxi(),
                        Colors.blue,
                        () => Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminTaxiScreen())),
                      ),
                      _buildToolCard(
                        context,
                        'Рассылка',
                        'Push-уведомления',
                        PhosphorIcons.paperPlaneTilt(),
                        Colors.pink,
                        () => Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminNotificationsScreen())),
                      ),
                      _buildToolCard(
                        context,
                        'Жалобы',
                        'Разрешение споров',
                        PhosphorIcons.warningCircle(),
                        Colors.red,
                        () => Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminReportsScreen())).then((_) => _refreshAdminData()),
                        badgeCount: _reportsCount,
                      ),
                      _buildToolCard(
                        context,
                        'Справочник',
                        'Кафе, медицина, СТО',
                        PhosphorIcons.storefront(),
                        const Color(0xFF10B981),
                        () => Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminDirectoryScreen())).then((_) => _refreshAdminData()),
                        badgeCount: _pendingDirectoryCount,
                      ),
                      _buildToolCard(
                        context,
                        'Обновление',
                        'Версия и шторка',
                        PhosphorIcons.rocketLaunch(),
                        Colors.deepPurple,
                        () => Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminAppVersionScreen())),
                      ),
                    ],
                  ),

                  const SizedBox(height: 26),
                  _buildSectionHeader('ЖИВАЯ ЛЕНТА ОБЪЯВЛЕНИЙ'),
                  const SizedBox(height: 12),
                  _buildLiveActivityStream(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          // Top Alert Banner
          AnimatedPositioned(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            top: _showBanner ? 16 : -120,
            left: 16,
            right: 16,
            child: _buildBannerWidget(),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w900,
        color: const Color(0xFF64748B),
        letterSpacing: 1.1,
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF1E1B4B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -24,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Панель управления',
                            style: GoogleFonts.inter(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF10B981),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'ОНЛАЙН СЕЙЧАС: $_onlineUsersCount • СЕРВЕРЫ АКТИВНЫ',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF34D399),
                                    letterSpacing: 0.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        PhosphorIcons.shieldCheckered(PhosphorIconsStyle.bold),
                        color: Colors.amber,
                        size: 26,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: Row(
                    children: [
                      _heroMiniStat('Активных', '$_activeAdsCount'),
                      _heroDivider(),
                      _heroMiniStat('Объявл. сегодня', '+$_adsTodayCount'),
                      _heroDivider(),
                      _heroMiniStat('Юзеров сегодня', '+$_newUsersTodayCount'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroMiniStat(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroDivider() {
    return Container(
      width: 1,
      height: 24,
      color: Colors.white.withValues(alpha: 0.15),
    );
  }

  Widget _buildUrgentActions() {
    return Column(
      children: [
        if (_pendingAdsCount > 0)
          _urgentCard(
            icon: PhosphorIcons.clockCountdown(PhosphorIconsStyle.bold),
            color: const Color(0xFFD97706),
            bgColor: const Color(0xFFFFFBEB),
            borderColor: const Color(0xFFFDE68A),
            text: '$_pendingAdsCount объявлений ждут модерации',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (c) => const AdminAdsScreen(initialTabIndex: 1)),
            ).then((_) => _refreshAdminData()),
          ),
        if (_pendingAdsCount > 0 && _reportsCount > 0) const SizedBox(height: 8),
        if (_reportsCount > 0)
          _urgentCard(
            icon: PhosphorIcons.warningOctagon(PhosphorIconsStyle.bold),
            color: const Color(0xFFDC2626),
            bgColor: const Color(0xFFFEF2F2),
            borderColor: const Color(0xFFFECACA),
            text: '$_reportsCount новых жалоб требуют внимания',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (c) => const AdminReportsScreen()),
            ).then((_) => _refreshAdminData()),
          ),
      ],
    );
  }

  Widget _urgentCard({
    required IconData icon,
    required Color color,
    required Color bgColor,
    required Color borderColor,
    required String text,
    required VoidCallback onTap,
  }) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickStat({
    required String label,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.06),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
            border: Border.all(color: color.withValues(alpha: 0.14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: color, size: 19),
                  ),
                  Icon(Icons.chevron_right, size: 16, color: Colors.grey[400]),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF64748B),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniInsightPill({
    required String label,
    required String value,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatShortRegDate(UserModel user) {
    if (!user.hasRegistrationDate) return 'дата не указана';
    final dt = user.registrationDate.toLocal();
    final now = DateTime.now();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (_isSameDay(dt, now)) return 'сегодня, $hh:$mm';
    if (_isSameDay(dt, now.subtract(const Duration(days: 1)))) return 'вчера, $hh:$mm';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d.$m $hh:$mm';
  }

  Widget _buildRecentUsersQueue() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: _recentUsers.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: Text(
                  'Загрузка очереди пользователей...',
                  style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 12.5),
                ),
              ),
            )
          : Column(
              children: _recentUsers.asMap().entries.map((entry) {
                final int idx = entry.key;
                final UserModel user = entry.value;
                final bool isNew24h = _isWithinDuration(user, const Duration(hours: 24));
                final bool hasHttpPhoto = user.photoUrl.startsWith('http://') ||
                    user.photoUrl.startsWith('https://');
                final String initial = user.name.trim().isNotEmpty
                    ? user.name.trim()[0].toUpperCase()
                    : 'U';
                final String contactOrCity = user.displayContact.isNotEmpty
                    ? '${user.displayContact} • ${user.location}'
                    : user.location;

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (c) => AdminUserCardScreen(uid: user.uid)),
                    ).then((_) => _refreshAdminData()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            child: Text(
                              '#${idx + 1}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF94A3B8),
                              ),
                            ),
                          ),
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              CircleAvatar(
                                radius: 19,
                                backgroundColor: const Color(0xFFF1F5F9),
                                backgroundImage: hasHttpPhoto
                                    ? CachedNetworkImageProvider(user.photoUrl)
                                    : null,
                                child: !hasHttpPhoto
                                    ? Text(
                                        initial,
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: const Color(0xFF475569),
                                        ),
                                      )
                                    : null,
                              ),
                              if (user.isOnline)
                                Positioned(
                                  right: -1,
                                  bottom: -1,
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 1.5),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        user.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    if (isNew24h) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981).withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          'NEW',
                                          style: GoogleFonts.inter(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w900,
                                            color: const Color(0xFF047857),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  contactOrCity,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _formatShortRegDate(user),
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF334155),
                                ),
                              ),
                              if (user.isVerified)
                                Text(
                                  'Верифиц.',
                                  style: GoogleFonts.inter(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF4A80F0),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right_rounded, size: 16, color: Colors.grey[400]),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildToolCard(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback onTap, {
    int badgeCount = 0,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: 23),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF0F172A),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      color: const Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (badgeCount > 0)
            Positioned(
              top: -5,
              right: -5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                child: Center(
                  child: Text(
                    badgeCount > 99 ? '99+' : '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatRelativeAdTime(DateTime ts) {
    final diff = DateTime.now().difference(ts.toLocal());
    if (diff.isNegative || diff.inMinutes < 1) return 'только что';
    if (diff.inMinutes < 60) return '${diff.inMinutes} мин назад';
    if (diff.inHours < 24) return '${diff.inHours} ч назад';
    return '${diff.inDays} дн назад';
  }

  Widget _buildLiveActivityStream() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('ads').orderBy('timestamp', descending: true).limit(6).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            );
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Text('Нет последних событий', style: GoogleFonts.inter(color: Colors.grey)),
            );
          }

          final lang = Provider.of<AppConfigProvider>(context, listen: false).language;

          return Column(
            children: docs.map((doc) {
              final data = Map<String, dynamic>.from(doc.data() as Map);
              data['id'] = doc.id;
              final ad = AdModel.fromMap(data, doc.id);
              final title = data['title'] ?? 'Объявление';
              final author = data['userName'] ?? 'Пользователь';
              final status = data['status'] ?? 'active';

              Color badgeColor = const Color(0xFF10B981);
              String statusLabel = 'АКТИВНО';
              if (status == 'pending') {
                badgeColor = Colors.orange;
                statusLabel = 'НА ПРОВЕРКЕ';
              } else if (status == 'rejected') {
                badgeColor = Colors.redAccent;
                statusLabel = 'ОТКЛОНЕНО';
              } else if (!ad.active) {
                badgeColor = Colors.grey;
                statusLabel = 'АРХИВ';
              }

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (c) => ProductDetailsScreen(ad: ad, lang: lang, onReport: (_) {}, heroPrefix: 'stream_'),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            status == 'pending' ? Icons.access_time_filled_rounded : Icons.shopping_bag_outlined,
                            color: badgeColor,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$author ➔ "$title"',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      '${ad.location} • ${ad.price > 0 ? '${ad.price.toInt()} ₸' : 'Договорная'} • ${_formatRelativeAdTime(ad.timestamp)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        color: const Color(0xFF64748B),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(PhosphorIcons.eye(), size: 12, color: const Color(0xFF4A80F0)),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${ad.views}',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF4A80F0),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusLabel,
                            style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.w900, color: badgeColor),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right_rounded, size: 16, color: Colors.grey[400]),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  Widget _buildBannerWidget() {
    if (_bannerTitle == null) return const SizedBox.shrink();
    return GestureDetector(
      onTap: () {
        setState(() => _showBanner = false);
        if (_bannerOnTap != null) _bannerOnTap!();
      },
      child: Material(
        elevation: 8,
        shadowColor: Colors.black.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.2), width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.notifications_active_rounded, color: Color(0xFF6366F1), size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_bannerTitle!, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                    const SizedBox(height: 2),
                    Text(_bannerBody!, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              IconButton(icon: const Icon(Icons.close_rounded, size: 20, color: Colors.grey), onPressed: () => setState(() => _showBanner = false)),
            ],
          ),
        ),
      ),
    );
  }

  void _showGlobalSearchDialog() {
    final searchCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom, top: 24, left: 20, right: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ГЛОБАЛЬНЫЙ ПОИСК ПО БАЗЕ', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            TextField(
              controller: searchCtrl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Имя, телефон, Telegram, email, город или заголовок...',
                prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18),
                filled: true,
                fillColor: const Color(0xFFF1F5F9),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
              onSubmitted: (query) {
                final q = query.trim();
                Navigator.pop(sheetCtx);
                if (q.isNotEmpty) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (c) => AdminAdsScreen(initialSearchQuery: q)),
                  );
                }
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final q = searchCtrl.text.trim();
                      Navigator.pop(sheetCtx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (c) => AdminAdsScreen(initialSearchQuery: q)),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4A80F0),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    icon: Icon(PhosphorIcons.package(), size: 17),
                    label: Text('Искать в объявлениях', style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 12.5)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final q = searchCtrl.text.trim();
                      Navigator.pop(sheetCtx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (c) => AdminUsersScreen(initialSearchQuery: q)),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0F172A),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: Icon(PhosphorIcons.users(), size: 17),
                    label: Text('Искать в юзерах', style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 12.5)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    ).whenComplete(searchCtrl.dispose);
  }
}
