import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_dish_editor_sheet.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_swipeable_photo_box.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/ad_viewer_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/screens/chat_screen.dart';
import 'package:iqmarket/services/device_identity_service.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/utils/fuzzy_matcher.dart';
import 'package:iqmarket/widgets/admin/ad_viewers_sheet.dart';
import 'package:iqmarket/widgets/auth_gate_bottom_sheet.dart';
import 'package:iqmarket/widgets/whatsapp_icon.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

class DirectoryDetailScreen extends StatefulWidget {
  final DirectoryItemModel item;
  final List<DirectoryReviewModel>? initialReviews;
  final String initialMenuSearch;
  final String? currentUserIdOverride;
  final bool? isAdminOverride;
  final Future<List<AdViewerRecord>> Function(String itemId)?
      viewersLoaderOverride;
  final bool trackViews;

  const DirectoryDetailScreen({
    super.key,
    required this.item,
    this.initialReviews,
    this.initialMenuSearch = '',
    this.currentUserIdOverride,
    this.isAdminOverride,
    this.viewersLoaderOverride,
    this.trackViews = true,
  });

  @override
  State<DirectoryDetailScreen> createState() => _DirectoryDetailScreenState();
}

class _DirectoryDetailScreenState extends State<DirectoryDetailScreen>
    with SingleTickerProviderStateMixin {
  late DirectoryItemModel _item;
  late TabController _tabController;
  String _selectedMenuCategory = 'Все';
  String _menuSearchFilter = '';
  int _photoIndex = 0;

  bool _reviewsLoaded = false;
  bool _reviewsLoading = false;
  String? _reviewsError;
  List<DirectoryReviewModel> _reviews = [];
  Set<String> _favoriteDishKeys = {};

  bool get _isCafe => _item.section == DirectorySection.cafe;
  bool get _isHotSprings => _item.section == DirectorySection.hotSprings;
  bool get _isHotels => _item.section == DirectorySection.hotels;
  bool get _isFlowers => _item.section == DirectorySection.flowers;
  bool get _isAccommodation => _isHotSprings || _isHotels;
  bool get _isMedicine => _item.section == DirectorySection.medicine;
  bool get _isMasters => _item.section == DirectorySection.masters;
  bool get _isAutoServices => _item.section == DirectorySection.autoServices;
  bool get _isEmergency => _item.section == DirectorySection.emergency;
  bool get _hasServicesList =>
      !_isCafe && !_isFlowers && !_isAccommodation && _item.menuItems.isNotEmpty;
  bool get _hasCatalog =>
      _isCafe || _isFlowers || _isAccommodation || _hasServicesList;
  int get _reviewsTabIndex => 1;
  int get _aboutTabIndex => _hasCatalog ? 2 : 0;

  String? get _effectiveUid =>
      widget.currentUserIdOverride ?? UserService.currentUid;

  bool? _isAdminFromServer;
  bool _didMutateItem = false;
  bool _isDeleting = false;
  bool _isDishSheetOpen = false;
  int _liveViewsCount = 0;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _itemViewsSub;

  int get _effectiveViews => math.max(_item.views, _liveViewsCount);

  bool get _isAdmin =>
      widget.isAdminOverride ??
      (_effectiveUid != null &&
          (_isAdminFromServer == true ||
              StorageService.getString('account_type') == 'admin'));

  bool get _isOwner =>
      _item.authorId.isNotEmpty &&
      _item.authorId == _effectiveUid &&
      !_item.id.startsWith('default_');

  bool get _canEditItem =>
      (_isOwner || _isAdmin) && !_item.id.startsWith('default_');

  bool get _canReport =>
      _item.authorId != _effectiveUid && !_item.id.startsWith('default_');

  String _dishFavoriteKey(DirectoryMenuItem dish) =>
      '${_item.id}:${dish.id.isNotEmpty ? dish.id : dish.name}';

  void _toggleFavoriteDish(DirectoryMenuItem dish) {
    AppHaptics.light();
    final key = _dishFavoriteKey(dish);
    setState(() {
      if (_favoriteDishKeys.contains(key)) {
        _favoriteDishKeys.remove(key);
      } else {
        _favoriteDishKeys.add(key);
      }
    });
    StorageService.setStringList(
      'favorite_directory_dishes',
      _favoriteDishKeys.toList(),
    );
  }

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _liveViewsCount = _item.views;
    _favoriteDishKeys = Set<String>.from(
      StorageService.getStringList('favorite_directory_dishes') ?? const [],
    );
    final rawMenuQuery = widget.initialMenuSearch.trim();
    if (rawMenuQuery.isNotEmpty &&
        _item.menuItems.any((m) => FuzzyMatcher.isMatch(
            rawMenuQuery, '${m.name} ${m.category} ${m.description}'))) {
      _menuSearchFilter = rawMenuQuery;
    }
    if (widget.initialReviews != null) {
      _reviews = widget.initialReviews!;
      _reviewsLoaded = true;
    }
    _tabController = TabController(length: _hasCatalog ? 3 : 2, vsync: this);
    _tabController.addListener(_handleTabChange);
    if (_effectiveUid != null &&
        StorageService.getString('account_type') != 'admin') {
      _syncAdminRoleFromServer();
    }
    if (widget.trackViews &&
        !_item.id.startsWith('default_') &&
        _item.status == 'approved') {
      _incrementViewCount();
    }
    if (_isAdmin && !_item.id.startsWith('default_')) {
      _subscribeAdminViews();
    }
  }

  void _subscribeAdminViews() {
    if (_itemViewsSub != null ||
        _item.id.startsWith('default_') ||
        Firebase.apps.isEmpty) {
      return;
    }
    try {
      _itemViewsSub = FirebaseFirestore.instance
          .collection('directory_items')
          .doc(_item.id)
          .snapshots()
          .listen((snap) {
        if (!snap.exists || !mounted) return;
        final rawViews = snap.data()?['views'];
        if (rawViews is num) {
          final freshViews = rawViews.toInt();
          if (freshViews > _liveViewsCount) {
            setState(() {
              _liveViewsCount = freshViews;
              if (freshViews > _item.views) {
                _item = _item.copyWith(views: freshViews);
              }
            });
            DirectoryService.updateCachedViews(_item.id, _effectiveViews);
          }
        }
      }, onError: (e) {
        debugPrint('[DirectoryDetailScreen] Admin views stream error: $e');
      });
    } catch (e) {
      debugPrint('[DirectoryDetailScreen] _subscribeAdminViews error: $e');
    }
  }

  Future<void> _fallbackIncrementViewsInFirestore(String localKey) async {
    if (Firebase.apps.isEmpty) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    if (StorageService.getBool(localKey)) return;
    try {
      final installId = await DeviceIdentityService.getInstallId();
      await FirebaseFirestore.instance
          .collection('directory_viewLogs')
          .doc('${uid}_${_item.id}')
          .set({
        'itemId': _item.id,
        'userId': uid,
        'viewerId': installId,
        'firstViewedAt': FieldValue.serverTimestamp(),
      });
      await FirebaseFirestore.instance
          .collection('directory_items')
          .doc(_item.id)
          .update({'views': FieldValue.increment(1)});
      await StorageService.setBool(localKey, true);
      final nextViews = _effectiveViews + 1;
      DirectoryService.updateCachedViews(_item.id, nextViews);
      if (mounted) {
        setState(() {
          _liveViewsCount = nextViews;
          _item = _item.copyWith(views: nextViews);
        });
      }
    } catch (fallbackErr) {
      debugPrint(
          '[DirectoryDetailScreen] Fallback view increment failed: $fallbackErr');
    }
  }

  Future<void> _incrementViewCount() async {
    if (Firebase.apps.isEmpty) return;
    final String localKey = 'viewed_dir_${_item.id}';
    final bool alreadyCountedLocally = StorageService.getBool(localKey);
    try {
      final installId = await DeviceIdentityService.getInstallId();
      final res = await FirebaseFunctions.instance
          .httpsCallable('incrementDirectoryViewCount')
          .call({'itemId': _item.id, 'viewerId': installId});

      final dynamic rawData = res.data;
      if (rawData is Map && rawData['views'] != null) {
        final int freshViews = (rawData['views'] as num).toInt();
        await StorageService.setBool(localKey, true);
        DirectoryService.updateCachedViews(_item.id, freshViews);
        if (mounted && freshViews > _effectiveViews) {
          setState(() {
            _liveViewsCount = freshViews;
            _item = _item.copyWith(views: freshViews);
          });
        }
      } else if (rawData is Map &&
          rawData['success'] == true &&
          !alreadyCountedLocally) {
        await _fallbackIncrementViewsInFirestore(localKey);
      }
    } catch (e) {
      debugPrint('[DirectoryDetailScreen] Error incrementing view count: $e');
      if (!alreadyCountedLocally) {
        await _fallbackIncrementViewsInFirestore(localKey);
      }
    }
  }

  void _openViewersSheet(String lang) {
    AppHaptics.light();
    AdViewersSheet.showForDirectory(
      context,
      item: _item.copyWith(views: _effectiveViews),
      lang: lang,
      viewersLoader: widget.viewersLoaderOverride,
    );
  }

  Widget _buildAdminViewsPill(String lang) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openViewersSheet(lang),
      child: Container(
        key: ValueKey('directory_detail_admin_views_${_item.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.visibility_outlined,
              size: 15,
              color: Color(0xFF2864E8),
            ),
            const SizedBox(width: 4),
            Text(
              '$_effectiveViews',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: const Color(0xFF2864E8),
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 15,
              color: Color(0xFF2864E8),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _syncAdminRoleFromServer() async {
    final uid = _effectiveUid;
    if (uid == null) return;
    try {
      final user = await UserService.getUserById(uid);
      if (user?.accountType == 'admin') {
        await StorageService.setString('account_type', 'admin');
        if (mounted) {
          setState(() => _isAdminFromServer = true);
          _subscribeAdminViews();
        }
      }
    } catch (e) {
      debugPrint('[DirectoryDetailScreen] _syncAdminRoleFromServer error: $e');
    }
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) return;
    if (mounted) {
      setState(() {});
    }
    if (_tabController.index == _reviewsTabIndex &&
        !_reviewsLoaded &&
        !_reviewsLoading &&
        _item.status == 'approved') {
      _loadReviews();
    }
  }

  Future<void> _loadReviews() async {
    if (_item.id.startsWith('default_')) {
      setState(() {
        _reviews = [];
        _reviewsLoaded = true;
      });
      return;
    }
    setState(() {
      _reviewsLoading = true;
      _reviewsError = null;
    });
    try {
      final list = await DirectoryService.getReviews(_item.id);
      if (!mounted) return;
      setState(() {
        _reviews = list;
        _reviewsLoaded = true;
        _reviewsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _reviewsError = e.toString();
        _reviewsLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _itemViewsSub?.cancel();
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  List<String> get _menuCategories {
    final cats = <String>{'Все'};
    for (final m in _item.menuItems) {
      if (m.category.trim().isNotEmpty) {
        cats.add(m.category.trim());
      }
    }
    return cats.toList();
  }

  void _shareItem(String lang) {
    final lines = <String>[
      '${_item.title} (${_item.city})',
      if (_item.address.isNotEmpty)
        '${TranslationService.t('dir_share_address', lang)}: ${_item.address}',
      if (_item.allPhones.isNotEmpty)
        '${TranslationService.t('dir_share_phone', lang)}: ${_item.allPhones.join(', ')}',
      if (_item.workingHours.isNotEmpty)
        '${TranslationService.t('dir_share_hours', lang)}: ${_item.workingHours}',
      TranslationService.t('dir_share_found_in', lang),
    ];
    SharePlus.instance.share(
      ShareParams(
        text: lines.join('\n'),
        subject: _item.title,
      ),
    );
  }

  bool get _canShowChatButton =>
      DirectoryItemModel.directoryChatEnabled &&
      _item.status == 'approved' &&
      _item.allowChat &&
      !_item.id.startsWith('default_') &&
      _item.authorId.isNotEmpty &&
      _item.authorId != 'system' &&
      _item.authorId != UserService.currentUid;

  Future<void> _openInAppChat(String lang) async {
    if (FirebaseAuth.instance.currentUser == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('auth_chat_prompt', lang),
      );
      return;
    }
    if (UserService.currentUid == _item.authorId) return;

    final chatAd = AdModel(
      id: 'dir_${_item.id}',
      title: _item.title,
      description: _item.description,
      price: 0.0,
      category: 'Directory',
      images: _item.photos,
      userId: _item.authorId,
      userName: _item.authorName.isNotEmpty ? _item.authorName : _item.title,
      userEmail: '',
      userPhone: _item.phone.isNotEmpty ? _item.phone : _item.whatsapp,
      timestamp: _item.createdAt,
      location: _item.city,
    );

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatScreen(ad: chatAd)),
    );
  }

  Future<void> _openOwnerEdit(String lang) async {
    final edited = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DirectorySubmitScreen(
          initialSection: _item.section,
          initialCity: _item.city,
          existingItem: _item,
          isAdminMode: _isAdmin,
        ),
      ),
    );
    if (edited == true && mounted) {
      _didMutateItem = true;
      final fresh = await DirectoryService.getItemById(
        _item.id,
        forceServer: true,
      );
      if (fresh != null && mounted) {
        setState(() => _item = fresh);
      } else if (mounted && !_isAdmin) {
        setState(() => _item = _item.copyWith(status: 'pending'));
      }
    }
  }

  Future<void> _handleAdminDelete(String lang) async {
    if (_isDeleting || !_isAdmin || _item.id.startsWith('default_')) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Удалить организацию?',
          style: GoogleFonts.inter(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF172033),
          ),
        ),
        content: Text(
          '«${_item.title}» будет удалена без возможности восстановления.',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: const Color(0xFF475569),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Отмена',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Удалить',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isDeleting = true);
    try {
      await DirectoryService.deleteItem(_item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Организация удалена'),
          backgroundColor: Color(0xFF16A879),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Не удалось удалить: $e'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openReportErrorSheet(
    String lang, {
    bool initialComplaint = false,
  }) async {
    final uid = _effectiveUid;
    if (uid == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('dir_auth_required', lang),
      );
      return;
    }

    const List<String> complaintReasonKeys = [
      'dir_complaint_fraud',
      'dir_complaint_quality',
      'dir_complaint_rude',
      'dir_complaint_fake',
      'dir_complaint_other',
    ];
    const List<String> errorReasonKeys = [
      'dir_err_no_answer',
      'dir_err_closed',
      'dir_err_wrong_info',
      'dir_err_wrong_prices',
      'dir_err_other',
    ];

    bool isComplaint = initialComplaint;
    String selectedKey =
        (isComplaint ? complaintReasonKeys : errorReasonKeys).first;
    final commentCtrl = TextEditingController();
    bool sending = false;

    final submittedComplaint = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final reasonKeys =
              isComplaint ? complaintReasonKeys : errorReasonKeys;
          final Color accent = isComplaint
              ? const Color(0xFFDC2626)
              : const Color(0xFF2864E8);
          final Color accentSoft = isComplaint
              ? const Color(0xFFFEF2F2)
              : const Color(0xFFEEF3FD);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(9),
                            onTap: sending
                                ? null
                                : () {
                                    if (!isComplaint) {
                                      setSheetState(() {
                                        isComplaint = true;
                                        selectedKey = complaintReasonKeys.first;
                                      });
                                    }
                                  },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isComplaint
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                                boxShadow: isComplaint
                                    ? [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.06),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    TranslationService.t(
                                      'dir_report_tab_complaint',
                                      lang,
                                    ),
                                    maxLines: 1,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: isComplaint
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isComplaint
                                          ? const Color(0xFFDC2626)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(9),
                            onTap: sending
                                ? null
                                : () {
                                    if (isComplaint) {
                                      setSheetState(() {
                                        isComplaint = false;
                                        selectedKey = errorReasonKeys.first;
                                      });
                                    }
                                  },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: !isComplaint
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                                boxShadow: !isComplaint
                                    ? [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.06),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    TranslationService.t(
                                      'dir_report_tab_error',
                                      lang,
                                    ),
                                    maxLines: 1,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: !isComplaint
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: !isComplaint
                                          ? const Color(0xFF2864E8)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    TranslationService.t(
                      isComplaint
                          ? 'dir_complain_title'
                          : 'dir_report_error_title',
                      lang,
                    ),
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF172033),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    TranslationService.t(
                      isComplaint ? 'dir_complain_sub' : 'dir_report_error_sub',
                      lang,
                    ),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: const Color(0xFF667085),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...reasonKeys.map((key) {
                    final label = TranslationService.t(key, lang);
                    final active = selectedKey == key;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setSheetState(() => selectedKey = key),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:
                              active ? accentSoft : const Color(0xFFF4F7FC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                active ? accent : const Color(0xFFE4E9F2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              active
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 19,
                              color:
                                  active ? accent : const Color(0xFF94A3B8),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                label,
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: const Color(0xFF172033),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  TextField(
                    controller: commentCtrl,
                    maxLines: 2,
                    maxLength: 300,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: const [CapitalizeFirstLetterFormatter()],
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF172033),
                    ),
                    decoration: InputDecoration(
                      hintText: TranslationService.t(
                        isComplaint
                            ? 'dir_complaint_comment_hint'
                            : 'dir_report_comment_hint',
                        lang,
                      ),
                      hintStyle: GoogleFonts.inter(
                        fontSize: 13.5,
                        color: const Color(0xFF94A3B8),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF4F7FC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: Color(0xFFE4E9F2)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: Color(0xFFE4E9F2)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: sending
                          ? null
                          : () async {
                              setSheetState(() => sending = true);
                              try {
                                await DirectoryService.reportItemError(
                                  item: _item,
                                  reporterUid: uid,
                                  reason: TranslationService.t(
                                    selectedKey,
                                    'Русский',
                                  ),
                                  comment:
                                      DirectoryActionHelpers.capitalizeFirst(
                                    commentCtrl.text,
                                  ),
                                  isComplaint: isComplaint,
                                );
                                if (ctx.mounted) {
                                  Navigator.pop(ctx, isComplaint);
                                }
                              } catch (e) {
                                setSheetState(() => sending = false);
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '${TranslationService.t('dir_err_prefix', lang)}$e',
                                      ),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: sending
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              TranslationService.t(
                                isComplaint
                                    ? 'dir_complaint_send_btn'
                                    : 'dir_report_send_btn',
                                lang,
                              ),
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (submittedComplaint != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            TranslationService.t(
              submittedComplaint
                  ? 'dir_complaint_sent_ok'
                  : 'dir_report_sent_ok',
              lang,
            ),
          ),
          backgroundColor: const Color(0xFF16A879),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openRateSheet(String lang) async {
    final uid = UserService.currentUid;
    if (uid == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('dir_auth_required', lang),
      );
      return;
    }
    if (_item.authorId == uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(TranslationService.t('dir_self_rate_err', lang)),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_item.status != 'approved' || _item.id.startsWith('default_')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(TranslationService.t('dir_rate_approved_only', lang)),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    int selectedRating = 5;
    final controller = TextEditingController();
    final List<File> reviewPhotos = [];
    final picker = ImagePicker();
    bool submitting = false;

    final updated = await showModalBottomSheet<DirectoryItemModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '${TranslationService.t('dir_rate_sheet_prefix', lang)} «${_item.title}»',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF172033),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final star = index + 1;
                  final active = star <= selectedRating;
                  return IconButton(
                    onPressed: () {
                      AppHaptics.selection();
                      setSheetState(() => selectedRating = star);
                    },
                    icon: Icon(
                      active ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 38,
                      color: active ? const Color(0xFFF59E0B) : Colors.grey.shade300,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                maxLines: 3,
                maxLength: 300,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: const [CapitalizeFirstLetterFormatter()],
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF172033),
                ),
                decoration: InputDecoration(
                  hintText: TranslationService.t('dir_review_hint', lang),
                  hintStyle: GoogleFonts.inter(
                    fontSize: 13.5,
                    color: const Color(0xFF94A3B8),
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF4F7FC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE4E9F2)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE4E9F2)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                TranslationService.t('dir_review_photos_label', lang),
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF667085),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (int i = 0; i < reviewPhotos.length; i++)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            reviewPhotos[i],
                            width: 68,
                            height: 68,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 3,
                          right: 3,
                          child: GestureDetector(
                            onTap: submitting
                                ? null
                                : () => setSheetState(
                                      () => reviewPhotos.removeAt(i),
                                    ),
                            child: Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (reviewPhotos.length < 3)
                    GestureDetector(
                      onTap: submitting
                          ? null
                          : () async {
                              final remaining = 3 - reviewPhotos.length;
                              if (remaining == 1) {
                                final file = await picker.pickImage(
                                  source: ImageSource.gallery,
                                  maxWidth: 1440,
                                  maxHeight: 1440,
                                  imageQuality: 90,
                                );
                                if (file != null) {
                                  setSheetState(
                                    () => reviewPhotos.add(File(file.path)),
                                  );
                                }
                              } else {
                                final files = await picker.pickMultiImage(
                                  maxWidth: 1440,
                                  maxHeight: 1440,
                                  imageQuality: 90,
                                  limit: remaining,
                                );
                                if (files.isNotEmpty) {
                                  setSheetState(() {
                                    reviewPhotos.addAll(
                                      files
                                          .take(remaining)
                                          .map((x) => File(x.path)),
                                    );
                                  });
                                }
                              }
                            },
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F7FC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFD4E1FA)),
                        ),
                        child: const Icon(
                          Icons.add_a_photo_outlined,
                          color: Color(0xFF2864E8),
                          size: 22,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          setSheetState(() => submitting = true);
                          try {
                            final uploadedUrls = <String>[];
                            for (final f in reviewPhotos.take(3)) {
                              final url =
                                  await DirectoryService.uploadReviewPhoto(
                                f,
                                uid,
                              );
                              if (url != null && url.isNotEmpty) {
                                uploadedUrls.add(url);
                              }
                            }
                            final name = StorageService.getString('user_name') ?? 'Пользователь';
                            final res = await DirectoryService.submitReview(
                              item: _item,
                              userId: uid,
                              userName: name,
                              rating: selectedRating,
                              comment: DirectoryActionHelpers.capitalizeFirst(
                                controller.text,
                              ),
                              photos: uploadedUrls,
                            );
                            if (ctx.mounted) Navigator.pop(ctx, res);
                          } catch (e) {
                            setSheetState(() => submitting = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text('${TranslationService.t('dir_review_send_err', lang)}$e'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2864E8),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          TranslationService.t('dir_send_review_btn', lang),
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _item = updated;
        _reviewsLoaded = false;
      });
      _loadReviews();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(TranslationService.t('dir_review_saved', lang)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = Provider.of<AppConfigProvider>(context);
    final lang = config.language;
    final isFav = config.isDirectoryFavorite(_item.id);
    if (_isEmergency) {
      return _buildOrganizationScaffold(context, config, lang, isFav);
    }
    final accent = _item.section.accentColor;
    final bool hasPhotos = _item.photos.isNotEmpty;
    final bool showMoreMenu =
        _canReport || (_isAdmin && !_item.id.startsWith('default_'));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _didMutateItem);
      },
      child: Scaffold(
      backgroundColor: Colors.white,
      bottomNavigationBar: _buildCatalogBottomBar(lang),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            pinned: true,
            automaticallyImplyLeading: false,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0.5,
            systemOverlayStyle: SystemUiOverlayStyle.dark,
            expandedHeight: hasPhotos ? 236 : 144,
            leadingWidth: 52,
            titleSpacing: 4,
            leading: Center(
              child: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: _circleNavBtn(
                  Icons.arrow_back_rounded,
                  () => Navigator.pop(context, _didMutateItem),
                ),
              ),
            ),
            title: innerBoxIsScrolled
                ? Text(
                    DirectoryActionHelpers.capitalizeFirst(_item.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF172033),
                    ),
                  )
                : null,
            actions: [
              if (_canEditItem) ...[
                Center(
                  child: _circleNavBtn(
                    Icons.edit_outlined,
                    () => _openOwnerEdit(lang),
                  ),
                ),
                const SizedBox(width: 5),
              ],
              Center(
                child: _circleNavBtn(
                  Icons.share_outlined,
                  () => _shareItem(lang),
                ),
              ),
              const SizedBox(width: 5),
              Center(
                child: Padding(
                  padding: EdgeInsets.only(right: showMoreMenu ? 0 : 10),
                  child: _circleNavBtn(
                    isFav
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    () => config.toggleDirectoryFavorite(_item.id),
                    iconColor: isFav
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF172033),
                  ),
                ),
              ),
              if (showMoreMenu) ...[
                const SizedBox(width: 5),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _buildMoreReportMenu(lang),
                  ),
                ),
              ],
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.pin,
              background: _buildHeroHeader(),
            ),
          ),
          SliverToBoxAdapter(
            child: _buildSummaryCard(lang, accent),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SliverTabBarDelegate(
              TabBar(
                controller: _tabController,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.subtextLight,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.label,
                labelPadding: const EdgeInsets.symmetric(horizontal: 10),
                indicator: const UnderlineTabIndicator(
                  borderSide: BorderSide(
                    color: AppColors.primary,
                    width: 3,
                  ),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(3),
                  ),
                  insets: EdgeInsets.symmetric(horizontal: 10),
                ),
                labelStyle: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                ),
                tabs: [
                  if (_hasCatalog) ...[
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          TranslationService.t(
                            _isAccommodation
                                ? 'dir_rooms_and_prices'
                                : _isFlowers
                                    ? 'dir_catalog_tab'
                                    : _hasServicesList
                                        ? (_isEmergency
                                            ? 'dir_contacts_tab'
                                            : 'dir_services_tab')
                                        : 'dir_menu',
                            lang,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ),
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${TranslationService.t('dir_reviews', lang)} (${_item.reviewsCount})',
                          maxLines: 1,
                        ),
                      ),
                    ),
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          TranslationService.t(
                            _isHotels
                                ? 'dir_about_hotel'
                                : _isFlowers
                                    ? 'dir_about_shop'
                                    : _isHotSprings
                                        ? 'dir_about_resort'
                                        : _isMedicine
                                            ? 'dir_about_clinic'
                                            : _isMasters
                                                ? 'dir_about_master'
                                                : _isAutoServices
                                                    ? 'dir_about_service'
                                                    : 'dir_about',
                            lang,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ] else ...[
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          TranslationService.t(
                            _isMasters
                                ? 'dir_about_master'
                                : _isAutoServices
                                    ? 'dir_about_service'
                                    : 'dir_services_info',
                            lang,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ),
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${TranslationService.t('dir_reviews', lang)} (${_item.reviewsCount})',
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            if (_hasCatalog) ...[
              _buildMenuTab(lang),
              _buildReviewsTab(lang),
              _buildAboutTab(lang),
            ] else ...[
              _buildAboutTab(lang),
              _buildReviewsTab(lang),
            ],
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildHeroHeader() {
    final bool hasPhotos = _item.photos.isNotEmpty;

    return Stack(
      fit: StackFit.expand,
      children: [
        hasPhotos
            ? PageView.builder(
                itemCount: _item.photos.length,
                onPageChanged: (i) => setState(() => _photoIndex = i),
                itemBuilder: (context, index) => GestureDetector(
                  onTap: () {
                    AppHaptics.light();
                    DirectoryPhotoViewer.openUrls(
                      context,
                      _item.photos,
                      initialIndex: index,
                      title: _item.title,
                    );
                  },
                  child: CachedNetworkImage(
                    imageUrl: _item.photos[index],
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      color: _item.section.gradientColors.first,
                    ),
                    errorWidget: (_, __, ___) => _buildPastelBanner(),
                  ),
                ),
              )
            : _buildPastelBanner(),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: 24,
          child: IgnorePointer(
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
            ),
          ),
        ),
        if (hasPhotos && _item.photos.length > 1)
          Positioned(
            bottom: 34,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_item.photos.length, (i) {
                  final active = i == _photoIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: active
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ),
        if (hasPhotos)
          Positioned(
            bottom: 32,
            right: 14,
            child: GestureDetector(
              onTap: () {
                AppHaptics.light();
                DirectoryPhotoViewer.openUrls(
                  context,
                  _item.photos,
                  initialIndex: _photoIndex,
                  title: _item.title,
                );
              },
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: _item.photos.length > 1 ? 10 : 8,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: _item.photos.length > 1
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.camera_alt_outlined,
                            size: 14,
                            color: Color(0xFF172033),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${_photoIndex + 1}/${_item.photos.length}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF172033),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      )
                    : const Icon(
                        Icons.fullscreen_rounded,
                        size: 16,
                        color: Color(0xFF172033),
                      ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPastelBanner() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF2F6FE), Color(0xFFE6EEFD)],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.90),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: DirectorySectionIcon(
                section: _item.section,
                size: 56,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _circleNavBtn(IconData icon, VoidCallback onTap, {Color? iconColor}) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon,
              size: 18, color: iconColor ?? const Color(0xFF172033)),
        ),
      ),
    );
  }

  Widget _buildMoreReportMenu(String lang) {
    final bool canDeleteAdmin = _isAdmin && !_item.id.startsWith('default_');
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 36,
        height: 36,
        child: PopupMenuButton<String>(
          padding: EdgeInsets.zero,
          color: Colors.white,
          constraints: const BoxConstraints(minWidth: 196, maxWidth: 256),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          icon: const Icon(
            Icons.more_vert_rounded,
            size: 18,
            color: Color(0xFF172033),
          ),
          onSelected: (value) {
            if (value == 'complaint') {
              _openReportErrorSheet(lang, initialComplaint: true);
            } else if (value == 'delete') {
              _handleAdminDelete(lang);
            }
          },
          itemBuilder: (_) => [
            if (_canReport)
              PopupMenuItem<String>(
                value: 'complaint',
                child: Row(
                  children: [
                    const Icon(
                      Icons.flag_outlined,
                      size: 19,
                      color: Color(0xFFDC2626),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        TranslationService.t('dir_complain_btn', lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (canDeleteAdmin)
              PopupMenuItem<String>(
                value: 'delete',
                enabled: !_isDeleting,
                child: Row(
                  children: [
                    const Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: Color(0xFFDC2626),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Удалить организацию',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailActionRow(
    String lang, {
    required String phone,
    required String whatsapp,
    required bool has2Gis,
    required String query2Gis,
  }) {
    if (phone.isEmpty && whatsapp.isEmpty && !has2Gis) {
      return const SizedBox.shrink();
    }

    Widget secondaryTile({
      required String tooltip,
      required Widget child,
      required Color bg,
      required Color border,
      required VoidCallback onTap,
      required double width,
    }) {
      return Tooltip(
        message: tooltip,
        child: SizedBox(
          width: width,
          height: 48,
          child: Material(
            color: bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: child,
            ),
          ),
        ),
      );
    }

    Widget secondaryWide({
      required String tooltip,
      required String label,
      Widget? leading,
      IconData? icon,
      required Color bg,
      required Color border,
      required Color fg,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            height: 48,
            child: Material(
              color: bg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (leading != null)
                        leading
                      else if (icon != null)
                        Icon(icon, size: 18, color: fg),
                      const SizedBox(width: 6),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: GoogleFonts.inter(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: fg,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (phone.isNotEmpty) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: SizedBox(
              height: 48,
              child: Material(
                color: const Color(0xFF2563EB),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => DirectoryActionHelpers.callPhones(
                    context,
                    _item.allPhones,
                    lang: lang,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.call_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              TranslationService.t('dir_call', lang),
                              maxLines: 1,
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (whatsapp.isNotEmpty) ...[
            const SizedBox(width: 8),
            secondaryTile(
              tooltip: TranslationService.t('dir_whatsapp', lang),
              width: 50,
              bg: const Color(0xFFE7F7EE),
              border: const Color(0xFFC6EED8),
              onTap: () => DirectoryActionHelpers.openWhatsApp(
                context,
                whatsapp,
                title: _item.title,
              ),
              child: const Center(child: WhatsAppIcon(size: 24)),
            ),
          ],
          if (has2Gis) ...[
            const SizedBox(width: 8),
            secondaryTile(
              tooltip: TranslationService.t('dir_2gis', lang),
              width: 54,
              bg: const Color(0xFFEEF4FF),
              border: const Color(0xFFD4E4FD),
              onTap: () => DirectoryActionHelpers.open2Gis(
                context,
                customUrl: _item.twoGisUrl,
                query: query2Gis,
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          size: 18,
                          color: Color(0xFF2563EB),
                        ),
                        Text(
                          TranslationService.t('dir_2gis', lang),
                          maxLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF2563EB),
                            height: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    }

    final List<Widget> secondary = [];
    if (whatsapp.isNotEmpty) {
      secondary.add(
        secondaryWide(
          tooltip: TranslationService.t('dir_whatsapp', lang),
          label: TranslationService.t('dir_whatsapp', lang),
          leading: const WhatsAppIcon(size: 19),
          bg: const Color(0xFFE7F7EE),
          border: const Color(0xFFBBEAD0),
          fg: const Color(0xFF15803D),
          onTap: () => DirectoryActionHelpers.openWhatsApp(
            context,
            whatsapp,
            title: _item.title,
          ),
        ),
      );
    }
    if (has2Gis) {
      secondary.add(
        secondaryWide(
          tooltip: TranslationService.t('dir_2gis', lang),
          label: TranslationService.t('dir_2gis', lang),
          icon: Icons.location_on_rounded,
          bg: const Color(0xFFE8F1FE),
          border: const Color(0xFFC7DCFD),
          fg: const Color(0xFF2563EB),
          onTap: () => DirectoryActionHelpers.open2Gis(
            context,
            customUrl: _item.twoGisUrl,
            query: query2Gis,
          ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (int i = 0; i < secondary.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          secondary[i],
        ],
      ],
    );
  }

  Widget _buildReportActionsCard(String lang) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEEF2F8)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openReportErrorSheet(lang, initialComplaint: true),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                const Icon(
                  Icons.flag_outlined,
                  size: 19,
                  color: Color(0xFFDC2626),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    TranslationService.t('dir_complain_btn', lang),
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFDC2626),
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: Color(0xFFDC2626),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSocialsCard(
    String lang, {
    EdgeInsetsGeometry margin = EdgeInsets.zero,
  }) {
    final hasInstagram = _item.instagramUrl.trim().isNotEmpty;
    final hasTikTok = _item.tiktokUrl.trim().isNotEmpty;
    if (!hasInstagram && !hasTikTok) return const SizedBox.shrink();
    return _orgCard(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              TranslationService.t('dir_we_in_socials', lang),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF172033),
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (hasInstagram)
            _orgSocialIconButton(
              tooltip: 'Instagram',
              backgroundColor: const Color(0xFFFFF1F5),
              borderColor: const Color(0xFFFBD5E1),
              icon: const _InstagramBrandIcon(size: 22),
              onTap: () => DirectoryActionHelpers.openInstagram(
                context,
                _item.instagramUrl,
              ),
            ),
          if (hasInstagram && hasTikTok) const SizedBox(width: 10),
          if (hasTikTok)
            _orgSocialIconButton(
              tooltip: 'TikTok',
              backgroundColor: const Color(0xFFF3F5F9),
              borderColor: const Color(0xFFE2E8F0),
              icon: const _TikTokBrandIcon(size: 22),
              onTap: () => DirectoryActionHelpers.openTikTok(
                context,
                _item.tiktokUrl,
              ),
            ),
        ],
      ),
    );
  }

  Widget _orgCircleNavBtn(
    IconData icon,
    VoidCallback onTap, {
    Color? iconColor,
    double iconSize = 19,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.88),
      shape: const CircleBorder(),
      elevation: 1.5,
      shadowColor: const Color(0xFF172033).withValues(alpha: 0.16),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(
            icon,
            size: iconSize,
            color: iconColor ?? const Color(0xFF172033),
          ),
        ),
      ),
    );
  }

  Widget _buildOrganizationScaffold(
    BuildContext context,
    AppConfigProvider config,
    String lang,
    bool isFav,
  ) {
    final bool hasPhotos = _item.photos.isNotEmpty;
    final double topPad = MediaQuery.paddingOf(context).top;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;
    final bool isNarrow = MediaQuery.sizeOf(context).width < 340;
    final String phone = _item.phone.trim();
    final String whatsapp = _item.whatsapp.trim();
    final bool has2Gis = _item.address.isNotEmpty || _item.twoGisUrl.isNotEmpty;
    final String query2Gis =
        '${_item.city} ${_item.address} ${_item.title}'.trim();

    final openStatus = (_item.is24Hours || _item.workingHours.isNotEmpty)
        ? DirectoryScheduleHelpers.evaluateOpenStatus(
            _item.workingHours,
            is24Hours: _item.is24Hours,
          )
        : null;
    final bool hasStatus = openStatus != null && openStatus.isOpen != null;
    final bool isOpen = openStatus?.isOpen == true;
    final bool isOnBreak = openStatus?.isOnBreak == true;
    final Color statusFg = isOnBreak
        ? const Color(0xFFD97706)
        : (isOpen ? const Color(0xFF16A879) : const Color(0xFFEF4444));
    final String statusText;
    if (!hasStatus) {
      statusText = '';
    } else if (openStatus.is24Hours) {
      statusText = '${TranslationService.t('dir_open_now', lang)} · 24/7';
    } else if (isOnBreak && openStatus.breakEndsAt != null) {
      statusText =
          '${TranslationService.t('dir_on_break', lang)} · ${TranslationService.t('dir_open_until', lang).replaceAll('{time}', openStatus.breakEndsAt!)}';
    } else if (isOnBreak) {
      statusText = TranslationService.t('dir_on_break', lang);
    } else if (isOpen && openStatus.closesAt != null) {
      statusText =
          '${TranslationService.t('dir_open_now', lang)} · ${TranslationService.t('dir_open_until', lang).replaceAll('{time}', openStatus.closesAt!)}';
    } else if (isOpen) {
      statusText = TranslationService.t('dir_open_now', lang);
    } else if (!isOpen && openStatus.opensAt != null) {
      statusText =
          '${TranslationService.t('dir_closed_now', lang)} · ${TranslationService.t('dir_closed_opens_at', lang).replaceAll('{time}', openStatus.opensAt!)}';
    } else {
      statusText = TranslationService.t('dir_closed_now', lang);
    }

    final bool hasActionRow =
        phone.isNotEmpty || whatsapp.isNotEmpty || has2Gis;
    final bool showMoreMenu =
        _canReport || (_isAdmin && !_item.id.startsWith('default_'));
    final int rightBtnCount = 2 + (_canEditItem ? 1 : 0) + (showMoreMenu ? 1 : 0);
    final double rightTitleInset = rightBtnCount * 41.0 + 18.0;

    final List<Widget> contactRows = [];
    final phones = _item.allPhones;
    for (int i = 0; i < phones.length; i++) {
      final number = phones[i];
      contactRows.add(
        _orgInlineInfoRow(
          icon: Icons.call_outlined,
          iconColor: const Color(0xFF64748B),
          label: i == 0
              ? TranslationService.t('dir_phone_short', lang)
              : '${TranslationService.t('dir_phone_short', lang)} ${i + 1}',
          value: number,
          onTap: () => DirectoryActionHelpers.callPhone(context, number),
          trailing: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => DirectoryActionHelpers.copyText(
              context,
              number,
              TranslationService.t('dir_phone_copied', lang),
            ),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.copy_rounded,
                size: 19,
                color: Color(0xFF64748B),
              ),
            ),
          ),
        ),
      );
    }
    if (whatsapp.isNotEmpty) {
      contactRows.add(
        _orgInlineInfoRow(
          leading: const WhatsAppIcon(size: 19),
          label: TranslationService.t('dir_whatsapp', lang),
          value: _item.whatsapp,
          onTap: () => DirectoryActionHelpers.openWhatsApp(
            context,
            _item.whatsapp,
            title: _item.title,
          ),
          trailing: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(
              Icons.mail_outline_rounded,
              size: 19,
              color: Color(0xFF64748B),
            ),
          ),
        ),
      );
    }
    if (_item.workingHours.isNotEmpty || _item.is24Hours) {
      final aboutStatus = DirectoryScheduleHelpers.evaluateOpenStatus(
        _item.workingHours,
        is24Hours: _item.is24Hours,
      );
      contactRows.add(
        _orgInlineInfoRow(
          icon: Icons.access_time_rounded,
          iconColor: const Color(0xFF64748B),
          label: TranslationService.t('dir_hours_label', lang),
          value: aboutStatus.is24Hours
              ? TranslationService.t('dir_open_247', lang)
              : _item.workingHours,
        ),
      );
    }
    if (has2Gis) {
      contactRows.add(
        _orgInlineInfoRow(
          icon: Icons.location_on_outlined,
          iconColor: const Color(0xFF64748B),
          label: TranslationService.t('dir_address_short', lang),
          value: _item.address.isNotEmpty
              ? '${_item.city}, ${DirectoryActionHelpers.capitalizeFirst(_item.address)}'
              : TranslationService.t('dir_open_2gis_link', lang),
          onTap: () => DirectoryActionHelpers.open2Gis(
            context,
            customUrl: _item.twoGisUrl,
            query: query2Gis,
          ),
          trailing: Text(
            TranslationService.t('dir_on_map', lang),
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2563EB),
            ),
          ),
        ),
      );
    }
    if (_canShowChatButton) {
      contactRows.add(
        _orgInlineInfoRow(
          icon: Icons.chat_bubble_outline_rounded,
          iconColor: const Color(0xFF2563EB),
          label: TranslationService.t('chat', lang),
          value: TranslationService.t('dir_chat_btn', lang),
          valueColor: const Color(0xFF2563EB),
          onTap: () => _openInAppChat(lang),
          trailing: const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: Color(0xFF2563EB),
          ),
        ),
      );
    }

    final bool hasInstagram = _item.instagramUrl.trim().isNotEmpty;
    final bool hasTikTok = _item.tiktokUrl.trim().isNotEmpty;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _didMutateItem);
      },
      child: Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            automaticallyImplyLeading: false,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0.5,
            systemOverlayStyle:
                hasPhotos ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
            expandedHeight: hasPhotos ? 248 : 164,
            leadingWidth: 56,
            leading: Center(
              child: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: _orgCircleNavBtn(
                  Icons.chevron_left_rounded,
                  () => Navigator.pop(context, _didMutateItem),
                  iconSize: 24,
                ),
              ),
            ),
            actions: [
              if (_canEditItem) ...[
                Center(
                  child: _orgCircleNavBtn(
                    Icons.edit_outlined,
                    () => _openOwnerEdit(lang),
                  ),
                ),
                const SizedBox(width: 5),
              ],
              Center(
                child: _orgCircleNavBtn(
                  Icons.share_outlined,
                  () => _shareItem(lang),
                ),
              ),
              const SizedBox(width: 5),
              Center(
                child: Padding(
                  padding: EdgeInsets.only(right: showMoreMenu ? 0 : 12),
                  child: _orgCircleNavBtn(
                    isFav
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    () => config.toggleDirectoryFavorite(_item.id),
                    iconColor: isFav
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF172033),
                  ),
                ),
              ),
              if (showMoreMenu) ...[
                const SizedBox(width: 5),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: _buildMoreReportMenu(lang),
                  ),
                ),
              ],
            ],
            flexibleSpace: LayoutBuilder(
              builder: (context, constraints) {
                final bool isCollapsed =
                    constraints.biggest.height <= topPad + kToolbarHeight + 18;
                return ColoredBox(
                  color: isCollapsed ? Colors.white : const Color(0xFFF4F7FC),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FlexibleSpaceBar(
                        collapseMode: CollapseMode.pin,
                        background: _buildOrgHeroBackground(lang, topPad),
                      ),
                      Positioned(
                        top: topPad,
                        left: isCollapsed ? 54 : 54,
                        right: rightTitleInset,
                        height: kToolbarHeight,
                        child: IgnorePointer(
                          child: Center(
                            child: isCollapsed
                                ? Text(
                                    DirectoryActionHelpers.capitalizeFirst(
                                      _item.title,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF172033),
                                    ),
                                  )
                                : Text(
                                    TranslationService.t(
                                      'dir_org_header',
                                      lang,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                      color: hasPhotos
                                          ? Colors.white
                                          : const Color(0xFF172033),
                                      shadows: hasPhotos
                                          ? [
                                              Shadow(
                                                color: Colors.black
                                                    .withValues(alpha: 0.45),
                                                blurRadius: 8,
                                              ),
                                            ]
                                          : null,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _orgCard(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              DirectoryActionHelpers.capitalizeFirst(
                                  _item.title),
                              style: GoogleFonts.inter(
                                fontSize: isNarrow ? 19.5 : 21,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF172033),
                                height: 1.2,
                              ),
                            ),
                          ),
                          if (hasStatus) ...[
                            const SizedBox(width: 10),
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: statusFg,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        statusText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (_isAdmin && !_item.id.startsWith('default_')) ...[
                        const SizedBox(height: 10),
                        _buildAdminViewsPill(lang),
                      ],
                    ],
                  ),
                ),
                if (hasActionRow)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: _buildDetailActionRow(
                      lang,
                      phone: phone,
                      whatsapp: whatsapp,
                      has2Gis: has2Gis,
                      query2Gis: query2Gis,
                    ),
                  ),
                if (hasPhotos) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${TranslationService.t('dir_about_photos_heading', lang)} (${_item.photos.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF172033),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            AppHaptics.light();
                            DirectoryPhotoViewer.openUrls(
                              context,
                              _item.photos,
                              initialIndex: 0,
                              title: _item.title,
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 17,
                                  color: Color(0xFF2563EB),
                                ),
                                Text(
                                  TranslationService.t(
                                    'dir_all_photos_short',
                                    lang,
                                  ),
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF2563EB),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _buildOrgPhotoStrip(),
                  ),
                ],
                if (_item.description.trim().isNotEmpty)
                  _orgCard(
                    margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.description_outlined,
                              size: 19,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                TranslationService.t(
                                  'dir_about_desc_heading',
                                  lang,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF172033),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          DirectoryActionHelpers.capitalizeFirst(
                            _item.description,
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            height: 1.45,
                            color: const Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (contactRows.isNotEmpty)
                  _orgCard(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslationService.t(
                            'dir_contacts_and_schedule',
                            lang,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF172033),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...contactRows,
                      ],
                    ),
                  ),
                if (_item.menuItems.isNotEmpty)
                  _orgCard(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslationService.t('dir_contacts_tab', lang),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF172033),
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (int i = 0; i < _item.menuItems.length; i++) ...[
                          if (i > 0)
                            const Divider(
                              height: 16,
                              thickness: 1,
                              color: Color(0xFFEEF2F8),
                            ),
                          _buildOrgDepartmentRow(_item.menuItems[i], lang),
                        ],
                      ],
                    ),
                  ),
                if (hasInstagram || hasTikTok)
                  _buildSocialsCard(
                    lang,
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  ),
                if (_item.paymentMethods.isNotEmpty)
                  _orgCard(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslationService.t('dir_payment_label', lang),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF172033),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _item.paymentMethods
                              .map(
                                (method) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F7FA),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFE3ECFC),
                                    ),
                                  ),
                                  child: Text(
                                    TranslationService
                                        .translateDirectorySubCategory(
                                      method,
                                      lang,
                                    ),
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF172033),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                if (_item.tags.isNotEmpty)
                  _orgCard(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslationService.t('dir_services_tags_title', lang),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF172033),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _item.tags
                              .map(
                                (tag) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF2F6FE),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFE3ECFC),
                                    ),
                                  ),
                                  child: Text(
                                    TranslationService
                                        .translateDirectorySubCategory(
                                      tag,
                                      lang,
                                    ),
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF2563EB),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                if (_canReport)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: _buildReportActionsCard(lang),
                  ),
                SizedBox(height: bottomPad + 24),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildOrgHeroBackground(String lang, double topPad) {
    final bool hasPhotos = _item.photos.isNotEmpty;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          hasPhotos
              ? PageView.builder(
                  itemCount: _item.photos.length,
                  onPageChanged: (i) => setState(() => _photoIndex = i),
                  itemBuilder: (context, index) => GestureDetector(
                    onTap: () {
                      AppHaptics.light();
                      DirectoryPhotoViewer.openUrls(
                        context,
                        _item.photos,
                        initialIndex: index,
                        title: _item.title,
                      );
                    },
                    child: CachedNetworkImage(
                      imageUrl: _item.photos[index],
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        color: _item.section.gradientColors.first,
                      ),
                      errorWidget: (_, __, ___) => _buildPastelBanner(),
                    ),
                  ),
                )
              : _buildPastelBanner(),
          if (hasPhotos) ...[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topPad + 76,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.42),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 54,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.34),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (hasPhotos && _item.photos.length > 1)
            Positioned(
              bottom: 14,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_item.photos.length, (i) {
                    final active = i == _photoIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 24 : 6,
                      height: 5,
                      decoration: BoxDecoration(
                        color: active
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
              ),
            ),
          if (hasPhotos)
            Positioned(
              bottom: 10,
              right: 14,
              child: GestureDetector(
                onTap: () {
                  AppHaptics.light();
                  DirectoryPhotoViewer.openUrls(
                    context,
                    _item.photos,
                    initialIndex: _photoIndex,
                    title: _item.title,
                  );
                },
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: _item.photos.length > 1 ? 10 : 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _item.photos.length > 1
                      ? Text(
                          '${_photoIndex + 1} ${TranslationService.t('dir_photo_of', lang)} ${_item.photos.length}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : const Icon(
                          Icons.fullscreen_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _orgCard({
    required EdgeInsetsGeometry margin,
    required EdgeInsetsGeometry padding,
    required Widget child,
  }) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEEF2F8)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF172033).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildOrgPhotoStrip() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double tileWidth =
            ((constraints.maxWidth - 16) / 3).floorToDouble().clamp(0.0, 200.0);
        final double tileHeight = tileWidth.clamp(84.0, 112.0);
        Widget buildTile(int index) {
          return GestureDetector(
            onTap: () {
              AppHaptics.light();
              DirectoryPhotoViewer.openUrls(
                context,
                _item.photos,
                initialIndex: index,
                title: _item.title,
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: tileWidth,
                height: tileHeight,
                child: CachedNetworkImage(
                  imageUrl: _item.photos[index],
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(
                    color: AppColors.bgLight,
                  ),
                  errorWidget: (_, __, ___) => Container(
                    color: AppColors.bgLight,
                    child: const Icon(
                      Icons.image_outlined,
                      size: 22,
                      color: AppColors.subtextDark,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        if (_item.photos.length <= 3) {
          return Row(
            children: [
              for (int i = 0; i < _item.photos.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                buildTile(i),
              ],
            ],
          );
        }

        return SizedBox(
          height: tileHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _item.photos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, index) => buildTile(index),
          ),
        );
      },
    );
  }

  Widget _orgInlineInfoRow({
    IconData? icon,
    Color? iconColor,
    Widget? leading,
    required String label,
    required String value,
    Widget? trailing,
    VoidCallback? onTap,
    Color? valueColor,
  }) {
    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: SizedBox(
              width: 22,
              child: Center(
                child: leading ??
                    (icon != null
                        ? Icon(icon, size: 19, color: iconColor)
                        : const SizedBox.shrink()),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: GoogleFonts.inter(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF64748B),
                      height: 1.4,
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: GoogleFonts.inter(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w600,
                      color: valueColor ?? const Color(0xFF172033),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing,
          ],
        ],
      ),
    );

    if (onTap == null) return rowContent;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: rowContent,
      ),
    );
  }

  Widget _buildOrgDepartmentRow(DirectoryMenuItem dish, String lang) {
    final String deptPhone = dish.phone.trim();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openDishDetailSheet(dish, lang),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DirectoryActionHelpers.capitalizeFirst(dish.name),
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF172033),
                        height: 1.25,
                      ),
                    ),
                    if (_hasDistinctDishDescription(dish)) ...[
                      const SizedBox(height: 3),
                      Text(
                        DirectoryActionHelpers.capitalizeFirst(
                          dish.description,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: const Color(0xFF64748B),
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (deptPhone.isNotEmpty) ...[
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () =>
                      DirectoryActionHelpers.callPhone(context, deptPhone),
                  child: Text(
                    deptPhone,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _orgSocialIconButton({
    required String tooltip,
    required Color backgroundColor,
    required Color borderColor,
    required Widget icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor, width: 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(child: icon),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(String lang, Color accent) {
    final String phone = _item.phone.trim();
    final String whatsapp = _item.whatsapp.trim();
    final bool has2Gis = _item.address.isNotEmpty || _item.twoGisUrl.isNotEmpty;
    final String query2Gis =
        '${_item.city} ${_item.address} ${_item.title}'.trim();
    final bool isNarrow = MediaQuery.sizeOf(context).width < 340;
    final String locationText = _item.address.isNotEmpty
        ? '${DirectoryActionHelpers.capitalizeFirst(_item.address)} • ${_item.city}'
        : _item.city;

    final openStatus = (_item.is24Hours || _item.workingHours.isNotEmpty)
        ? DirectoryScheduleHelpers.evaluateOpenStatus(
            _item.workingHours,
            is24Hours: _item.is24Hours,
          )
        : null;
    final bool hasStatus = openStatus != null && openStatus.isOpen != null;
    final bool isOpen = openStatus?.isOpen == true;
    final bool isOnBreak = openStatus?.isOnBreak == true;
    final Color statusFg = isOnBreak
        ? const Color(0xFFD97706)
        : (isOpen ? const Color(0xFF16A879) : const Color(0xFFEF4444));
    final String statusLabel = isOnBreak
        ? TranslationService.t('dir_on_break', lang)
        : TranslationService.t(isOpen ? 'dir_open_now' : 'dir_closed_now', lang);
    final bool hasActionRow =
        phone.isNotEmpty || whatsapp.isNotEmpty || has2Gis;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  DirectoryActionHelpers.capitalizeFirst(_item.title),
                  style: GoogleFonts.inter(
                    fontSize: isNarrow ? 21 : 23,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                    height: 1.2,
                  ),
                ),
              ),
              if (hasStatus) ...[
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => _tabController.animateTo(_aboutTabIndex),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: statusFg,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          statusLabel,
                          maxLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: statusFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (_item.subCategory.isNotEmpty ||
              _item.reviewsCount > 0 ||
              (hasStatus && openStatus.is24Hours) ||
              _item.hasDelivery ||
              (_isAdmin && !_item.id.startsWith('default_'))) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_item.subCategory.isNotEmpty)
                  Text(
                    TranslationService.translateDirectorySubCategory(
                      _item.subCategory,
                      lang,
                    ),
                    style: GoogleFonts.inter(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF334155),
                    ),
                  ),
                if (_item.subCategory.isNotEmpty && _item.reviewsCount > 0)
                  Text(
                    '·',
                    style: GoogleFonts.inter(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                if (_item.reviewsCount > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: Color(0xFFF5B014),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        _item.ratingAvg.toStringAsFixed(1),
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '(${_item.reviewsCount})',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                if (hasStatus && openStatus.is24Hours)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5FD),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '24/7',
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF334155),
                      ),
                    ),
                  ),
                if (_item.hasDelivery)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5FD),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      TranslationService.translateDeliveryLabel(
                        _item.deliveryType,
                        lang,
                        compact: true,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF334155),
                      ),
                    ),
                  ),
                if (_isAdmin && !_item.id.startsWith('default_'))
                  _buildAdminViewsPill(lang),
              ],
            ),
          ],
          if (locationText.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.location_on_rounded,
                    size: 16,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    locationText,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF64748B),
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (hasActionRow) ...[
            const SizedBox(height: 14),
            _buildDetailActionRow(
              lang,
              phone: phone,
              whatsapp: whatsapp,
              has2Gis: has2Gis,
              query2Gis: query2Gis,
            ),
          ],
        ],
      ),
    );
  }

  Widget? _buildCatalogBottomBar(String lang) {
    if (!_hasCatalog || _tabController.index != 0 || _isDishSheetOpen) {
      return null;
    }
    final bool hasPhone = _item.phone.trim().isNotEmpty;
    final bool hasWa = _item.whatsapp.trim().isNotEmpty;
    if (!hasPhone && !hasWa) return null;

    final String ctaLabel = TranslationService.t(
      _isAccommodation
          ? 'dir_price_call_book'
          : _hasServicesList
              ? 'dir_service_call_book'
              : 'dir_dish_call_order',
      lang,
    );

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEEF2F8))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              if (hasPhone)
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () => DirectoryActionHelpers.callPhones(
                        context,
                        _item.allPhones,
                        lang: lang,
                      ),
                      icon: const Icon(Icons.call_rounded, size: 19),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          ctaLabel,
                          maxLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
              if (hasPhone && hasWa) ...[
                const SizedBox(width: 10),
                Tooltip(
                  message: TranslationService.t('dir_whatsapp', lang),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Material(
                      color: const Color(0xFF16A879),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => DirectoryActionHelpers.openWhatsApp(
                          context,
                          _item.whatsapp,
                          title: _item.title,
                        ),
                        child: const Center(
                          child: WhatsAppIcon(
                            size: 24,
                            color: Colors.white,
                            handsetColor: Color(0xFF16A879),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ] else if (!hasPhone && hasWa)
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () => DirectoryActionHelpers.openWhatsApp(
                        context,
                        _item.whatsapp,
                        title: _item.title,
                      ),
                      icon: const WhatsAppIcon(
                        size: 20,
                        color: Colors.white,
                        handsetColor: Color(0xFF16A879),
                      ),
                      label: Text(
                        TranslationService.t(
                          _isAccommodation
                              ? 'dir_price_book_wa'
                              : 'dir_dish_order_wa',
                          lang,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A879),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuTab(String lang) {
    final categories = _menuCategories;
    final items = _item.menuItems.where((m) {
      if (_selectedMenuCategory != 'Все' &&
          m.category.trim() != _selectedMenuCategory) {
        return false;
      }
      if (_menuSearchFilter.isNotEmpty &&
          !FuzzyMatcher.isMatch(
              _menuSearchFilter, '${m.name} ${m.category} ${m.description}')) {
        return false;
      }
      return true;
    }).toList();

    if (_item.menuItems.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            TranslationService.t(
              _isAccommodation
                  ? 'dir_price_not_added'
                  : _isFlowers
                      ? 'dir_catalog_not_added'
                      : 'dir_menu_not_added',
              lang,
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFF667085),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.of(context).padding.bottom + 24,
      ),
      children: [
        if (_menuSearchFilter.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: InputChip(
              label: Text(
                '«$_menuSearchFilter»',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFC2410C),
                ),
              ),
              backgroundColor: const Color(0xFFFFF7ED),
              side: const BorderSide(color: Color(0xFFFED7AA)),
              deleteIcon: const Icon(Icons.close_rounded,
                  size: 16, color: Color(0xFFC2410C)),
              onDeleted: () => setState(() => _menuSearchFilter = ''),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (categories.length > 2) ...[
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = categories[index];
                final selected = cat == _selectedMenuCategory;
                return ChoiceChip(
                  label: Text(TranslationService.translateDirectorySubCategory(cat, lang)),
                  selected: selected,
                  onSelected: (_) =>
                      setState(() => _selectedMenuCategory = cat),
                  selectedColor: const Color(0xFF2864E8),
                  backgroundColor: Colors.white,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : const Color(0xFF172033),
                  ),
                  side: BorderSide(
                    color: selected
                        ? const Color(0xFF2864E8)
                        : const Color(0xFFE4E9F2),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Icon(
              _isAccommodation
                  ? Icons.apartment_rounded
                  : _isFlowers
                      ? Icons.local_florist_rounded
                      : _hasServicesList
                          ? (_isMedicine
                              ? Icons.medical_services_outlined
                              : Icons.design_services_outlined)
                          : Icons.restaurant_rounded,
              size: 20,
              color: const Color(0xFF2563EB),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                TranslationService.t(
                  _isAccommodation
                      ? 'dir_rooms_and_prices'
                      : _isFlowers
                          ? 'dir_catalog_tab'
                          : _hasServicesList
                              ? 'dir_popular_services'
                              : 'dir_menu',
                  lang,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF172033),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  if (_selectedMenuCategory != 'Все' ||
                      _menuSearchFilter.isNotEmpty) {
                    setState(() {
                      _selectedMenuCategory = 'Все';
                      _menuSearchFilter = '';
                    });
                  } else {
                    _openAllDishesSheet(lang);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        TranslationService.t(
                          _isAccommodation
                              ? 'dir_all_prices'
                              : _isFlowers
                                  ? 'dir_all_products'
                                  : _hasServicesList
                                      ? 'dir_all_services'
                                      : 'dir_all_dishes',
                          lang,
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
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
        const SizedBox(height: 12),
        if (_isAccommodation)
          ...items.map((dish) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEEF2F8)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF172033).withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openDishDetailSheet(dish, lang),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (dish.allPhotos.isNotEmpty)
                        SizedBox(
                          height: 150,
                          width: double.infinity,
                          child: DirectorySwipeablePhotoBox(
                            photos: dish.allPhotos,
                            fallback: _buildGridMediaPlaceholder(),
                            placeholder: Container(
                              color: const Color(0xFFF2F6FE),
                            ),
                            showCounterBadge: true,
                            dotsAlignment: Alignment.bottomLeft,
                            onTap: (_) => _openDishDetailSheet(dish, lang),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DirectoryActionHelpers.capitalizeFirst(dish.name),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF172033),
                                height: 1.25,
                              ),
                            ),
                            if (_hasDistinctDishDescription(dish)) ...[
                              const SizedBox(height: 4),
                              Text(
                                DirectoryActionHelpers.capitalizeFirst(
                                  dish.description,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: const Color(0xFF64748B),
                                  height: 1.3,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      dish.price > 0
                                          ? DirectoryActionHelpers.formatTenge(
                                              dish.price,
                                            )
                                          : TranslationService.t(
                                              'dir_price_negotiable',
                                              lang,
                                            ),
                                      style: GoogleFonts.inter(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF172033),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Material(
                                  color: const Color(0xFF2563EB),
                                  borderRadius: BorderRadius.circular(10),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () =>
                                        _openDishDetailSheet(dish, lang),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 7,
                                      ),
                                      child: Text(
                                        TranslationService.t(
                                          'dir_choose_btn',
                                          lang,
                                        ),
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          })
        else if (_hasServicesList)
          ...items.map((dish) {
            final isDishFav = _favoriteDishKeys.contains(_dishFavoriteKey(dish));
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEEF2F8)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF172033).withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openDishDetailSheet(dish, lang),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (dish.allPhotos.isNotEmpty)
                        SizedBox(
                          height: 150,
                          width: double.infinity,
                          child: DirectorySwipeablePhotoBox(
                            photos: dish.allPhotos,
                            fallback: _buildGridMediaPlaceholder(),
                            placeholder: Container(
                              color: const Color(0xFFF2F6FE),
                            ),
                            showCounterBadge: true,
                            dotsAlignment: Alignment.bottomLeft,
                            onTap: (_) => _openDishDetailSheet(dish, lang),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DirectoryActionHelpers.capitalizeFirst(dish.name),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF172033),
                                height: 1.25,
                              ),
                            ),
                            if (_hasDistinctDishDescription(dish)) ...[
                              const SizedBox(height: 4),
                              Text(
                                DirectoryActionHelpers.capitalizeFirst(
                                  dish.description,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: const Color(0xFF64748B),
                                  height: 1.3,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      _isEmergency
                                          ? dish.phone
                                          : (dish.price > 0
                                              ? DirectoryActionHelpers
                                                  .formatTenge(
                                                  dish.price,
                                                )
                                              : TranslationService.t(
                                                  'dir_price_negotiable',
                                                  lang,
                                                )),
                                      style: GoogleFonts.inter(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF2563EB),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () => _toggleFavoriteDish(dish),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: isDishFav
                                          ? const Color(0xFFFEE2E2)
                                          : const Color(0xFFF2F6FE),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      isDishFav
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 17,
                                      color: isDishFav
                                          ? const Color(0xFFEF4444)
                                          : const Color(0xFF2563EB),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          })
        else
          GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 214,
          ),
          itemBuilder: (context, index) {
            final dish = items[index];
            final isDishFav = _favoriteDishKeys.contains(_dishFavoriteKey(dish));
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEEF2F8)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF172033).withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _openDishDetailSheet(dish, lang),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 118,
                        width: double.infinity,
                        child: DirectorySwipeablePhotoBox(
                          photos: dish.allPhotos,
                          fallback: _buildGridMediaPlaceholder(),
                          placeholder: Container(
                            color: const Color(0xFFF2F6FE),
                          ),
                          showCounterBadge: true,
                          dotsAlignment: Alignment.bottomLeft,
                          onTap: (_) => _openDishDetailSheet(dish, lang),
                        ),
                      ),
                      Expanded(
                        child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(
                            textScaler: MediaQuery.textScalerOf(context)
                                .clamp(maxScaleFactor: 1.15),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(11, 8, 9, 9),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DirectoryActionHelpers.capitalizeFirst(
                                    dish.name,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF172033),
                                    height: 1.2,
                                  ),
                                ),
                                if (_hasDistinctDishDescription(dish)) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    DirectoryActionHelpers.capitalizeFirst(
                                      dish.description,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      color: const Color(0xFF64748B),
                                      height: 1.2,
                                    ),
                                  ),
                                ],
                                const Spacer(),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          DirectoryActionHelpers.formatTenge(
                                            dish.price,
                                          ),
                                          style: GoogleFonts.inter(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF2563EB),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    GestureDetector(
                                      onTap: () => _toggleFavoriteDish(dish),
                                      behavior: HitTestBehavior.opaque,
                                      child: Container(
                                        width: 30,
                                        height: 30,
                                        decoration: BoxDecoration(
                                          color: isDishFav
                                              ? const Color(0xFFFEE2E2)
                                              : const Color(0xFFF2F6FE),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          isDishFav
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          size: 16,
                                          color: isDishFav
                                              ? const Color(0xFFEF4444)
                                              : const Color(0xFF2563EB),
                                        ),
                                      ),
                                    ),
                                  ],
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
            );
          },
        ),
      ],
    );
  }

  Future<void> _openAllDishesSheet(String lang) async {
    AppHaptics.light();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${TranslationService.t(_isAccommodation ? 'dir_all_prices' : _isFlowers ? 'dir_all_products' : 'dir_all_dishes', lang)} (${_item.menuItems.length})',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF172033),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF667085),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFEAF0F8)),
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(16),
                itemCount: _item.menuItems.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (ctx, index) {
                  final dish = _item.menuItems[index];
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.pop(ctx);
                      _openDishDetailSheet(dish, lang);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F7FC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFEAF0F8)),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 56,
                            height: 56,
                            child: DirectorySwipeablePhotoBox(
                              photos: dish.allPhotos,
                              borderRadius: BorderRadius.circular(10),
                              fallback: _buildGridMediaPlaceholder(),
                              showDots: true,
                              onTap: (_) {
                                Navigator.pop(ctx);
                                _openDishDetailSheet(dish, lang);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DirectoryActionHelpers.capitalizeFirst(
                                    dish.name,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF172033),
                                  ),
                                ),
                                if (_hasDistinctDishDescription(dish)) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    DirectoryActionHelpers.capitalizeFirst(
                                      dish.description,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: const Color(0xFF667085),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (!_isEmergency || dish.phone.isNotEmpty)
                            Text(
                              _isEmergency
                                  ? dish.phone
                                  : (dish.price > 0
                                      ? DirectoryActionHelpers.formatTenge(
                                          dish.price,
                                        )
                                      : TranslationService.t(
                                          'dir_price_negotiable',
                                          lang,
                                        )),
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF2864E8),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openDishDetailSheet(
    DirectoryMenuItem dish,
    String lang,
  ) async {
    AppHaptics.light();
    final priceText = _isEmergency
        ? dish.phone
        : (dish.price > 0
            ? DirectoryActionHelpers.formatTenge(dish.price)
            : TranslationService.t('dir_price_negotiable', lang));
    final String callTarget =
        (_isEmergency && dish.phone.trim().isNotEmpty)
            ? dish.phone.trim()
            : _item.phone;
    final bool hasPhone = callTarget.trim().isNotEmpty;
    final bool hasWa = _item.whatsapp.trim().isNotEmpty;

    if (mounted) setState(() => _isDishSheetOpen = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        barrierColor: Colors.black.withValues(alpha: 0.45),
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dish.allPhotos.isNotEmpty)
                      Stack(
                        children: [
                          _DishPhotoCarousel(
                            photos: dish.allPhotos,
                            title: dish.name,
                            subtitle: priceText,
                            isHotSprings: _isAccommodation,
                            edgeToEdge: true,
                          ),
                          Positioned(
                            top: 10,
                            left: 0,
                            right: 0,
                            child: IgnorePointer(
                              child: Center(
                                child: Container(
                                  width: 38,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 12,
                            right: 12,
                            child: Tooltip(
                              message:
                                  MaterialLocalizations.of(ctx).closeButtonTooltip,
                              child: Material(
                                color: Colors.white.withValues(alpha: 0.94),
                                shape: const CircleBorder(),
                                elevation: 2,
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => Navigator.pop(ctx),
                                  child: const SizedBox(
                                    width: 36,
                                    height: 36,
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 20,
                                      color: Color(0xFF172033),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 10),
                          Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFFCBD5E1),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 14, 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    DirectoryActionHelpers.capitalizeFirst(
                                      dish.name,
                                    ),
                                    style: GoogleFonts.inter(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF172033),
                                      height: 1.22,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Tooltip(
                                  message: MaterialLocalizations.of(ctx)
                                      .closeButtonTooltip,
                                  child: Material(
                                    color: const Color(0xFFF1F5F9),
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: () => Navigator.pop(ctx),
                                      child: const SizedBox(
                                        width: 36,
                                        height: 36,
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 20,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: Color(0xFFEEF2F8),
                          ),
                        ],
                      ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        dish.allPhotos.isNotEmpty ? 16 : 14,
                        20,
                        18,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (dish.allPhotos.isNotEmpty) ...[
                            Text(
                              DirectoryActionHelpers.capitalizeFirst(dish.name),
                              style: GoogleFonts.inter(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF172033),
                                height: 1.22,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF4FF),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFDCE7FB),
                                  ),
                                ),
                                child: Text(
                                  priceText,
                                  style: GoogleFonts.inter(
                                    fontSize: 18.5,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                              if (dish.category.trim().isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFF4E8),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _isAccommodation
                                            ? Icons.sell_outlined
                                            : _isFlowers
                                                ? Icons.local_florist_rounded
                                                : Icons
                                                    .local_fire_department_rounded,
                                        size: 14,
                                        color: const Color(0xFFEA580C),
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          TranslationService
                                              .translateDirectorySubCategory(
                                            dish.category,
                                            lang,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFFC2410C),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          if (_item.title.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(
                                  Icons.storefront_outlined,
                                  size: 15,
                                  color: Color(0xFF64748B),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    DirectoryActionHelpers.capitalizeFirst(
                                      _item.title,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (_hasDistinctDishDescription(dish)) ...[
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFE6EDF7),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    TranslationService.t(
                                      _isAccommodation
                                          ? 'dir_price_about_title'
                                          : _isFlowers
                                              ? 'dir_product_about_title'
                                              : _hasServicesList
                                                  ? 'dir_service_about_title'
                                                  : 'dir_dish_about_title',
                                      lang,
                                    ),
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    DirectoryActionHelpers.capitalizeFirst(
                                      dish.description,
                                    ),
                                    style: GoogleFonts.inter(
                                      fontSize: 14.5,
                                      height: 1.5,
                                      color: const Color(0xFF1E293B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_canEditItem) ...[
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _editDishDirectly(
                                    dish,
                                    lang,
                                    focusDescription:
                                        dish.description.trim().isEmpty,
                                  );
                                },
                                icon: const Icon(
                                  Icons.edit_note_rounded,
                                  size: 20,
                                ),
                                label: Text(
                                  TranslationService.t(
                                    dish.description.trim().isEmpty
                                        ? 'dir_dish_add_desc_btn'
                                        : (_isAccommodation
                                            ? 'dir_price_edit_btn'
                                            : _isFlowers
                                                ? 'dir_product_edit_btn'
                                                : _isEmergency
                                                    ? 'dir_edit_contact_title'
                                                    : _hasServicesList
                                                        ? 'dir_edit_service_title'
                                                        : 'dir_dish_edit_btn'),
                                    lang,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF2563EB),
                                  backgroundColor: const Color(0xFFF2F6FE),
                                  side: const BorderSide(
                                    color: Color(0xFFDCE7FB),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (hasPhone || hasWa)
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: Color(0xFFEEF2F8)),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (hasWa && hasPhone) ...[
                        Tooltip(
                          message: TranslationService.t(
                            _isAccommodation
                                ? 'dir_price_book_wa'
                                : 'dir_dish_order_wa',
                            lang,
                          ),
                          child: Material(
                            color: const Color(0xFFE7F7EE),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: const BorderSide(
                                color: Color(0xFFBBEAD0),
                              ),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => DirectoryActionHelpers.openWhatsApp(
                                ctx,
                                _item.whatsapp,
                                customMessage: _isAccommodation
                                    ? 'Здравствуйте! Хочу забронировать «${dish.name}» ($priceText) в «${_item.title}».'
                                    : _isFlowers
                                        ? 'Здравствуйте! Хочу заказать «${dish.name}» ($priceText) в «${_item.title}».'
                                        : _hasServicesList
                                            ? 'Здравствуйте! Хочу уточнить по услуге «${dish.name}» ($priceText) в «${_item.title}».'
                                            : 'Здравствуйте! Хочу уточнить по блюду «${dish.name}» ($priceText) в «${_item.title}».',
                              ),
                              child: const SizedBox(
                                width: 52,
                                height: 48,
                                child: Center(
                                  child: WhatsAppIcon(size: 24),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ] else if (hasWa && !hasPhone)
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  DirectoryActionHelpers.openWhatsApp(
                                ctx,
                                _item.whatsapp,
                                customMessage: _isAccommodation
                                    ? 'Здравствуйте! Хочу забронировать «${dish.name}» ($priceText) в «${_item.title}».'
                                    : _isFlowers
                                        ? 'Здравствуйте! Хочу заказать «${dish.name}» ($priceText) в «${_item.title}».'
                                        : _hasServicesList
                                            ? 'Здравствуйте! Хочу уточнить по услуге «${dish.name}» ($priceText) в «${_item.title}».'
                                            : 'Здравствуйте! Хочу уточнить по блюду «${dish.name}» ($priceText) в «${_item.title}».',
                              ),
                              icon: const WhatsAppIcon(
                                size: 20,
                                color: Colors.white,
                                handsetColor: Color(0xFF16A879),
                              ),
                              label: Text(
                                TranslationService.t(
                                  _isAccommodation
                                      ? 'dir_price_book_wa'
                                      : 'dir_dish_order_wa',
                                  lang,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF16A879),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (hasPhone)
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: () => DirectoryActionHelpers.callPhone(
                                ctx,
                                callTarget,
                              ),
                              icon: const Icon(Icons.call_rounded, size: 19),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  TranslationService.t(
                                    _isAccommodation
                                        ? 'dir_price_call_book'
                                        : _hasServicesList
                                            ? 'dir_service_call_book'
                                            : 'dir_dish_call_order',
                                    lang,
                                  ),
                                  maxLines: 1,
                                  style: GoogleFonts.inter(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF3B82F6),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    } finally {
      if (mounted) setState(() => _isDishSheetOpen = false);
    }
  }

  Future<void> _editDishDirectly(
    DirectoryMenuItem dish,
    String lang, {
    bool focusDescription = false,
  }) async {
    final draft = await DirectoryDishEditorSheet.show(
      context,
      lang: lang,
      existingDish: dish,
      focusDescription: focusDescription,
      isHotSprings: _isAccommodation,
      section: _item.section,
      maxPhotos: DirectoryDishEditorSheet.maxDishPhotos,
    );
    if (draft == null || !mounted) return;
    final uid = UserService.currentUid;
    if (uid == null) return;

    try {
      final finalPhotos = List<String>.from(draft.item.allPhotos);
      for (final file in draft.localPhotos) {
        if (finalPhotos.length >= DirectoryDishEditorSheet.maxDishPhotos) {
          break;
        }
        final uploaded = await DirectoryService.uploadDirectoryPhoto(
          file,
          uid,
          isMenuPhoto: true,
        );
        if (uploaded != null) finalPhotos.add(uploaded);
      }

      final updatedDish = draft.item.copyWith(
        photoUrl: finalPhotos.isNotEmpty ? finalPhotos.first : '',
        photoUrls: finalPhotos,
      );
      final updatedMenu = List<DirectoryMenuItem>.from(_item.menuItems);
      final matchIdx = updatedMenu.indexWhere(
        (m) =>
            (dish.id.isNotEmpty && m.id == dish.id) ||
            identical(m, dish) ||
            (m.name == dish.name && m.price == dish.price),
      );
      if (matchIdx >= 0) {
        updatedMenu[matchIdx] = updatedDish;
      } else {
        updatedMenu.add(updatedDish);
      }

      final updatedItem = _item.copyWith(
        menuItems: updatedMenu,
        status: _isAdmin ? _item.status : 'pending',
        rejectionReason: _isAdmin ? _item.rejectionReason : '',
        updatedAt: DateTime.now(),
      );

      if (_isAdmin) {
        await DirectoryService.updateItemByAdmin(updatedItem);
      } else {
        await DirectoryService.updateItemByOwner(updatedItem);
      }

      if (!mounted) return;
      _didMutateItem = true;
      setState(() => _item = updatedItem);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            TranslationService.t(
              _isAdmin
                  ? (_isAccommodation
                      ? 'dir_price_saved'
                      : _isFlowers
                          ? 'dir_product_saved'
                          : _hasServicesList
                              ? 'dir_service_saved'
                              : 'dir_dish_saved')
                  : 'dir_edit_sent_success',
              lang,
            ),
          ),
          backgroundColor: const Color(0xFF16A879),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${TranslationService.t('dir_save_error', lang)}$e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  bool _hasDistinctDishDescription(DirectoryMenuItem dish) {
    final desc = dish.description.trim();
    if (desc.isEmpty) return false;
    return desc.toLowerCase() != dish.name.trim().toLowerCase();
  }

  Widget _buildGridMediaPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _isHotels
              ? const [Color(0xFFF3F0FF), Color(0xFFE4DEFC)]
              : _isFlowers
                  ? const [Color(0xFFFFF0F6), Color(0xFFFCDCE9)]
                  : _isHotSprings
                      ? const [Color(0xFFE0F7FA), Color(0xFFB2EBF2)]
                      : const [Color(0xFFFFF6E5), Color(0xFFFFDFB0)],
        ),
      ),
      child: Center(
        child: Icon(
          _isHotels
              ? Icons.hotel_rounded
              : _isFlowers
                  ? Icons.local_florist_rounded
                  : _isHotSprings
                      ? Icons.hot_tub_rounded
                      : Icons.restaurant_menu_rounded,
          color: _isHotels
              ? const Color(0xFF7C5CE0)
              : _isFlowers
                  ? const Color(0xFFEC4899)
                  : _isHotSprings
                      ? const Color(0xFF0891B2)
                      : const Color(0xFFEA580C),
          size: 34,
        ),
      ),
    );
  }

  Widget _compactInfoRow({
    IconData? icon,
    Color? iconColor,
    Widget? leading,
    required String label,
    required String value,
    Widget? trailing,
    VoidCallback? onTap,
    Color? valueColor,
  }) {
    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 24,
            child: Center(
              child: leading ??
                  (icon != null
                      ? Icon(icon, size: 20, color: iconColor)
                      : const SizedBox.shrink()),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: valueColor ?? const Color(0xFF172033),
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing,
          ],
        ],
      ),
    );

    if (onTap == null) return rowContent;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: rowContent,
      ),
    );
  }

  Widget _buildAboutTab(String lang) {
    final List<Widget> contactRows = [];

    final phones = _item.allPhones;
    for (int i = 0; i < phones.length; i++) {
      final number = phones[i];
      contactRows.add(
        _compactInfoRow(
          icon: Icons.call_outlined,
          iconColor: const Color(0xFF64748B),
          label: i == 0
              ? TranslationService.t('dir_phone_short', lang)
              : '${TranslationService.t('dir_phone_short', lang)} ${i + 1}',
          value: number,
          onTap: () => DirectoryActionHelpers.callPhone(context, number),
          trailing: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => DirectoryActionHelpers.copyText(
              context,
              number,
              TranslationService.t('dir_phone_copied', lang),
            ),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.copy_rounded,
                size: 19,
                color: Color(0xFF64748B),
              ),
            ),
          ),
        ),
      );
    }

    if (_item.whatsapp.isNotEmpty) {
      contactRows.add(
        _compactInfoRow(
          leading: const WhatsAppIcon(size: 20),
          label: TranslationService.t('dir_whatsapp', lang),
          value: _item.whatsapp,
          onTap: () => DirectoryActionHelpers.openWhatsApp(
            context,
            _item.whatsapp,
            title: _item.title,
          ),
          trailing: const Icon(
            Icons.mail_outline_rounded,
            size: 19,
            color: Color(0xFF64748B),
          ),
        ),
      );
    }

    if (_item.workingHours.isNotEmpty || _item.is24Hours) {
      final aboutStatus = DirectoryScheduleHelpers.evaluateOpenStatus(
        _item.workingHours,
        is24Hours: _item.is24Hours,
      );
      contactRows.add(
        _compactInfoRow(
          icon: Icons.access_time_rounded,
          iconColor: const Color(0xFF64748B),
          label: TranslationService.t('dir_hours_short', lang),
          value: aboutStatus.is24Hours
              ? TranslationService.t('dir_open_247', lang)
              : _item.workingHours,
        ),
      );
    }

    if (_item.address.isNotEmpty || _item.twoGisUrl.isNotEmpty) {
      contactRows.add(
        _compactInfoRow(
          icon: Icons.location_on_outlined,
          iconColor: const Color(0xFF64748B),
          label: TranslationService.t('dir_address_short', lang),
          value: _item.address.isNotEmpty
              ? '${_item.city}, ${DirectoryActionHelpers.capitalizeFirst(_item.address)}'
              : TranslationService.t('dir_open_2gis_link', lang),
          onTap: () => DirectoryActionHelpers.open2Gis(
            context,
            customUrl: _item.twoGisUrl,
            query: '${_item.city} ${_item.address} ${_item.title}'.trim(),
          ),
          trailing: Text(
            TranslationService.t('dir_on_map', lang),
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2563EB),
            ),
          ),
        ),
      );
    }

    if (_item.hasDelivery) {
      contactRows.add(
        _compactInfoRow(
          icon: Icons.delivery_dining_rounded,
          iconColor: const Color(0xFF16A879),
          label: TranslationService.t('dir_delivery_label', lang),
          value: TranslationService.translateDeliveryLabel(
            _item.deliveryType,
            lang,
          ),
        ),
      );
    }

    if (_canShowChatButton) {
      contactRows.add(
        _compactInfoRow(
          icon: Icons.chat_bubble_outline_rounded,
          iconColor: const Color(0xFF2563EB),
          label: TranslationService.t('chat', lang),
          value: TranslationService.t('dir_chat_btn', lang),
          valueColor: const Color(0xFF2563EB),
          onTap: () => _openInAppChat(lang),
          trailing: const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: Color(0xFF2563EB),
          ),
        ),
      );
    }

    final List<Widget> children = [];

    if (_item.photos.isNotEmpty) {
      children.add(
        Row(
          children: [
            Flexible(
              flex: 5,
              fit: FlexFit.tight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      TranslationService.t(
                        _isMasters
                            ? 'dir_about_work_photos_heading'
                            : 'dir_about_photos_heading',
                        lang,
                      ),
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF172033),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '(${_item.photos.length})',
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              flex: 4,
              child: Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    AppHaptics.light();
                    DirectoryPhotoViewer.openUrls(
                      context,
                      _item.photos,
                      initialIndex: 0,
                      title: _item.title,
                    );
                  },
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            TranslationService.t('dir_view_all_photos', lang),
                            maxLines: 1,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2563EB),
                            ),
                          ),
                          const SizedBox(width: 4),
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
              ),
            ),
          ],
        ),
      );
      children.add(const SizedBox(height: 10));
      children.add(_buildAboutPhotoStrip());
      children.add(const SizedBox(height: 14));
    }

    if (_item.description.isNotEmpty || contactRows.isNotEmpty) {
      children.add(
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFEEF2F8)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF172033).withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_item.description.isNotEmpty) ...[
                Row(
                  children: [
                    const Icon(
                      Icons.description_outlined,
                      size: 19,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        TranslationService.t('dir_about_desc_heading', lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF172033),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  DirectoryActionHelpers.capitalizeFirst(_item.description),
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: const Color(0xFF334155),
                  ),
                ),
              ],
              if (_item.description.isNotEmpty && contactRows.isNotEmpty)
                const Divider(
                  height: 28,
                  thickness: 1,
                  color: Color(0xFFEEF2F8),
                ),
              if (contactRows.isNotEmpty) ...[
                Text(
                  TranslationService.t('dir_contacts_info_title', lang),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF172033),
                  ),
                ),
                const SizedBox(height: 4),
                ...contactRows,
              ],
            ],
          ),
        ),
      );
      children.add(const SizedBox(height: 12));
    }

    if (_item.instagramUrl.trim().isNotEmpty ||
        _item.tiktokUrl.trim().isNotEmpty) {
      children.add(_buildSocialsCard(lang));
      children.add(const SizedBox(height: 12));
    }

    if (_item.paymentMethods.isNotEmpty) {
      children.add(
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFEEF2F8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                TranslationService.t('dir_payment_label', lang),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF172033),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _item.paymentMethods
                    .map(
                      (method) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F7FA),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFE3ECFC),
                          ),
                        ),
                        child: Text(
                          TranslationService.translateDirectorySubCategory(
                            method,
                            lang,
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF172033),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      );
      children.add(const SizedBox(height: 12));
    }

    if (_item.tags.isNotEmpty) {
      children.add(
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFEEF2F8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                TranslationService.t('dir_services_tags_title', lang),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF172033),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _item.tags
                    .map(
                      (tag) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F6FE),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFE3ECFC),
                          ),
                        ),
                        child: Text(
                          TranslationService.translateDirectorySubCategory(
                            tag,
                            lang,
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      );
      children.add(const SizedBox(height: 12));
    }

    if (_canReport) {
      children.add(_buildReportActionsCard(lang));
    }

    return ColoredBox(
      color: const Color(0xFFF5F7FA),
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          MediaQuery.of(context).padding.bottom + 24,
        ),
        children: children,
      ),
    );
  }

  Widget _buildAboutPhotoStrip() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double tileWidth =
            ((constraints.maxWidth - 16) / 3).floorToDouble().clamp(0.0, 200.0);
        const double tileHeight = 96;
        Widget buildTile(int index) {
          return GestureDetector(
            onTap: () {
              AppHaptics.light();
              DirectoryPhotoViewer.openUrls(
                context,
                _item.photos,
                initialIndex: index,
                title: _item.title,
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: tileWidth,
                height: tileHeight,
                child: CachedNetworkImage(
                  imageUrl: _item.photos[index],
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(
                    color: AppColors.bgLight,
                  ),
                  errorWidget: (_, __, ___) => Container(
                    color: AppColors.bgLight,
                    child: const Icon(
                      Icons.image_outlined,
                      size: 22,
                      color: AppColors.subtextDark,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        if (_item.photos.length <= 3) {
          return Row(
            children: [
              for (int i = 0; i < _item.photos.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                buildTile(i),
              ],
            ],
          );
        }

        return SizedBox(
          height: tileHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _item.photos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, index) => buildTile(index),
          ),
        );
      },
    );
  }

  Widget _buildRateButton(String lang) {
    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2864E8).withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: () => _openRateSheet(lang),
        icon: const Icon(Icons.star_rounded, size: 20),
        label: Text(
          TranslationService.t('dir_rate_btn', lang),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2864E8),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  String _formatReviewDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d.$m.${dt.year}';
  }

  Future<void> _openOwnerReplySheet(
    String lang,
    DirectoryReviewModel review,
  ) async {
    final controller = TextEditingController(text: review.ownerReply);
    bool saving = false;

    final updated = await showModalBottomSheet<DirectoryReviewModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '${TranslationService.t('dir_owner_reply_badge', lang)} — ${review.userName}',
                style: GoogleFonts.inter(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF172033),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 4,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: const [CapitalizeFirstLetterFormatter()],
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF172033),
                ),
                decoration: InputDecoration(
                  hintText: TranslationService.t('dir_reply_hint', lang),
                  hintStyle: GoogleFonts.inter(
                    fontSize: 13.5,
                    color: const Color(0xFF94A3B8),
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF4F7FC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE4E9F2)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE4E9F2)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final text = DirectoryActionHelpers.capitalizeFirst(
                            controller.text,
                          );
                          if (text.isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            final res = await DirectoryService.replyToReview(
                              item: _item,
                              review: review,
                              replyText: text,
                              authorName: _item.title,
                            );
                            if (ctx.mounted) Navigator.pop(ctx, res);
                          } catch (e) {
                            setSheetState(() => saving = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text('${TranslationService.t('dir_reply_send_err', lang)}$e'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2864E8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          TranslationService.t('dir_send_reply_btn', lang),
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        final idx = _reviews.indexWhere((r) => r.id == updated.id);
        if (idx >= 0) _reviews[idx] = updated;
      });
    }
  }

  Widget _buildReviewsTab(String lang) {
    final canRate =
        _item.status == 'approved' && !_item.id.startsWith('default_');
    final canReply = _isOwner || _isAdmin;
    if (_reviewsLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_reviewsError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                TranslationService.t('dir_reviews_load_err', lang),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFF667085),
                ),
              ),
              TextButton(
                onPressed: _loadReviews,
                child: Text(
                  TranslationService.t('try_again', lang),
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_reviews.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            28,
            24,
            MediaQuery.of(context).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.rate_review_outlined,
                  size: 54, color: Colors.grey.shade300),
              const SizedBox(height: 10),
              Text(
                TranslationService.t('dir_no_reviews_title', lang),
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF667085),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                TranslationService.t('dir_no_reviews_sub', lang),
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                    fontSize: 13, color: const Color(0xFF94A3B8)),
              ),
              if (canRate) ...[
                const SizedBox(height: 18),
                _buildRateButton(lang),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        MediaQuery.of(context).padding.bottom + 24,
      ),
      itemCount: _reviews.length + (canRate ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (canRate && index == 0) {
          return _buildRateButton(lang);
        }
        final rev = _reviews[canRate ? index - 1 : index];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE4E9F2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: const Color(0xFFEEF3FD),
                    child: Text(
                      rev.userName.isNotEmpty
                          ? rev.userName[0].toUpperCase()
                          : 'П',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF2864E8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rev.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF172033),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          _formatReviewDate(rev.createdAt),
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFF667085),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      5,
                      (i) => Icon(
                        i < rev.rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 16,
                        color: i < rev.rating
                            ? const Color(0xFFF59E0B)
                            : Colors.grey.shade300,
                      ),
                    ),
                  ),
                ],
              ),
              if (rev.comment.isNotEmpty) ...[
                const SizedBox(height: 9),
                Text(
                  rev.comment,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w400,
                    height: 1.45,
                    color: const Color(0xFF172033),
                  ),
                ),
              ],
              if (rev.photos.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 68,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: rev.photos.length.clamp(0, 3),
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => DirectoryPhotoViewer.openUrls(
                        context,
                        rev.photos,
                        initialIndex: i,
                        title: rev.userName,
                        subtitle: _formatReviewDate(rev.createdAt),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(
                          imageUrl: rev.photos[i],
                          width: 68,
                          height: 68,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            width: 68,
                            height: 68,
                            color: const Color(0xFFF4F7FC),
                          ),
                          errorWidget: (_, __, ___) => Container(
                            width: 68,
                            height: 68,
                            color: const Color(0xFFF4F7FC),
                            child: const Icon(
                              Icons.broken_image_outlined,
                              size: 20,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (rev.ownerReply.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F7FC),
                    borderRadius: BorderRadius.circular(12),
                    border: const Border(
                      left: BorderSide(color: Color(0xFF2864E8), width: 3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              TranslationService.t(
                                'dir_owner_reply_badge',
                                lang,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF2864E8),
                              ),
                            ),
                          ),
                          if (rev.ownerReplyAt != null)
                            Text(
                              _formatReviewDate(rev.ownerReplyAt!),
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: const Color(0xFF667085),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rev.ownerReply,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          height: 1.4,
                          color: const Color(0xFF172033),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (canReply) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _openOwnerReplySheet(lang, rev),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(
                      Icons.reply_rounded,
                      size: 16,
                      color: Color(0xFF2864E8),
                    ),
                    label: Text(
                      TranslationService.t(
                        rev.ownerReply.isNotEmpty
                            ? 'dir_edit_reply_btn'
                            : 'dir_reply_btn',
                        lang,
                      ),
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF2864E8),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar _tabBar;
  _SliverTabBarDelegate(this._tabBar);

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE4E9F2), width: 1),
        ),
      ),
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) => false;
}

class _DishPhotoCarousel extends StatefulWidget {
  final List<String> photos;
  final String title;
  final String subtitle;
  final bool isHotSprings;
  final bool edgeToEdge;

  const _DishPhotoCarousel({
    required this.photos,
    required this.title,
    required this.subtitle,
    required this.isHotSprings,
    this.edgeToEdge = false,
  });

  @override
  State<_DishPhotoCarousel> createState() => _DishPhotoCarouselState();
}

class _DishPhotoCarouselState extends State<_DishPhotoCarousel> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    return ClipRRect(
      borderRadius: widget.edgeToEdge
          ? BorderRadius.zero
          : BorderRadius.circular(18),
      child: SizedBox(
        height: widget.edgeToEdge ? 260 : 220,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              itemCount: photos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (ctx, i) => GestureDetector(
                onTap: () {
                  AppHaptics.light();
                  DirectoryPhotoViewer.openUrls(
                    ctx,
                    photos,
                    initialIndex: i,
                    title: widget.title,
                    subtitle: widget.subtitle,
                  );
                },
                child: CachedNetworkImage(
                  imageUrl: photos[i],
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(
                    color: const Color(0xFFF2F6FE),
                  ),
                  errorWidget: (_, __, ___) => Container(
                    color: const Color(0xFFF2F6FE),
                    child: Icon(
                      widget.isHotSprings
                          ? Icons.hot_tub_rounded
                          : Icons.restaurant_menu_rounded,
                      size: 42,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 64,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.34),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 52,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.28),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (photos.length > 1)
              Positioned(
                bottom: 12,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(photos.length, (i) {
                      final active = i == _index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: active ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            Positioned(
              bottom: 10,
              right: 12,
              child: GestureDetector(
                onTap: () {
                  AppHaptics.light();
                  DirectoryPhotoViewer.openUrls(
                    context,
                    photos,
                    initialIndex: _index,
                    title: widget.title,
                    subtitle: widget.subtitle,
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.58),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: photos.length > 1
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.camera_alt_outlined,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${_index + 1}/${photos.length}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        )
                      : const Icon(
                          Icons.fullscreen_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InstagramBrandIcon extends StatelessWidget {
  final double size;

  const _InstagramBrandIcon({this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _InstagramBrandPainter()),
    );
  }
}

class _InstagramBrandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Rect.fromLTWH(s * 0.08, s * 0.08, s * 0.84, s * 0.84);
    final shader = const LinearGradient(
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
      colors: [
        Color(0xFFFEDA75),
        Color(0xFFFA7E1E),
        Color(0xFFD62976),
        Color(0xFF962FBF),
        Color(0xFF4F5BD5),
      ],
    ).createShader(rect);

    final strokePaint = Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.11
      ..isAntiAlias = true;

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(s * 0.24)),
      strokePaint,
    );

    canvas.drawCircle(
      Offset(s * 0.5, s * 0.5),
      s * 0.19,
      strokePaint,
    );

    final dotPaint = Paint()
      ..shader = shader
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawCircle(
      Offset(s * 0.72, s * 0.28),
      s * 0.065,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TikTokBrandIcon extends StatelessWidget {
  final double size;

  const _TikTokBrandIcon({this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _TikTokBrandPainter()),
    );
  }
}

class _TikTokBrandPainter extends CustomPainter {
  void _drawNote(Canvas canvas, Size size, Color color, Offset offset) {
    final s = size.width;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    final stemPath = Path()
      ..moveTo(s * 0.52, s * 0.12)
      ..lineTo(s * 0.65, s * 0.12)
      ..cubicTo(s * 0.66, s * 0.26, s * 0.75, s * 0.34, s * 0.88, s * 0.35)
      ..lineTo(s * 0.88, s * 0.48)
      ..cubicTo(s * 0.78, s * 0.48, s * 0.70, s * 0.44, s * 0.64, s * 0.39)
      ..lineTo(s * 0.64, s * 0.66)
      ..cubicTo(s * 0.64, s * 0.81, s * 0.52, s * 0.91, s * 0.38, s * 0.91)
      ..cubicTo(s * 0.24, s * 0.91, s * 0.14, s * 0.80, s * 0.14, s * 0.66)
      ..cubicTo(s * 0.14, s * 0.52, s * 0.25, s * 0.42, s * 0.40, s * 0.42)
      ..lineTo(s * 0.43, s * 0.42)
      ..lineTo(s * 0.43, s * 0.55)
      ..lineTo(s * 0.40, s * 0.55)
      ..cubicTo(s * 0.33, s * 0.55, s * 0.27, s * 0.60, s * 0.27, s * 0.66)
      ..cubicTo(s * 0.27, s * 0.73, s * 0.32, s * 0.78, s * 0.38, s * 0.78)
      ..cubicTo(s * 0.45, s * 0.78, s * 0.51, s * 0.73, s * 0.51, s * 0.65)
      ..lineTo(s * 0.52, s * 0.12)
      ..close();

    canvas.drawPath(stemPath, paint);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shift = size.width * 0.045;
    _drawNote(canvas, size, const Color(0xFF25F4EE), Offset(-shift, -shift * 0.5));
    _drawNote(canvas, size, const Color(0xFFFE2C55), Offset(shift, shift * 0.5));
    _drawNote(canvas, size, const Color(0xFF111827), Offset.zero);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
