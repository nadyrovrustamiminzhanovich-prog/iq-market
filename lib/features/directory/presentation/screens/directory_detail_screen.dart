import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_dish_editor_sheet.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/screens/chat_screen.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/utils/fuzzy_matcher.dart';
import 'package:iqmarket/widgets/auth_gate_bottom_sheet.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

class DirectoryDetailScreen extends StatefulWidget {
  final DirectoryItemModel item;
  final List<DirectoryReviewModel>? initialReviews;
  final String initialMenuSearch;

  const DirectoryDetailScreen({
    super.key,
    required this.item,
    this.initialReviews,
    this.initialMenuSearch = '',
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

  bool get _isCafe => _item.section == DirectorySection.cafe;
  bool get _isHotSprings => _item.section == DirectorySection.hotSprings;
  bool get _hasCatalog => _isCafe || _isHotSprings;

  bool get _isAdmin =>
      UserService.currentUid != null &&
      StorageService.getString('account_type') == 'admin';

  bool get _isOwner =>
      _item.authorId.isNotEmpty &&
      _item.authorId == UserService.currentUid &&
      !_item.id.startsWith('default_');

  bool get _canEditItem =>
      (_isOwner || _isAdmin) && !_item.id.startsWith('default_');

  @override
  void initState() {
    super.initState();
    _item = widget.item;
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
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) return;
    final int reviewsTabIndex = _hasCatalog ? 2 : 1;
    if (_tabController.index == reviewsTabIndex &&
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

  void _shareItem() {
    final lines = <String>[
      '${_item.title} (${_item.city})',
      if (_item.address.isNotEmpty) 'Адрес: ${_item.address}',
      if (_item.phone.isNotEmpty) 'Тел: ${_item.phone}',
      if (_item.workingHours.isNotEmpty) 'Режим: ${_item.workingHours}',
      'Найдено в IQ-Market',
    ];
    SharePlus.instance.share(
      ShareParams(
        text: lines.join('\n'),
        subject: _item.title,
      ),
    );
  }

  bool get _canShowChatButton =>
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

  Future<void> _openReportErrorSheet(String lang) async {
    final uid = UserService.currentUid;
    if (uid == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('dir_auth_required', lang),
      );
      return;
    }

    const List<String> reasonKeys = [
      'dir_err_no_answer',
      'dir_err_closed',
      'dir_err_wrong_info',
      'dir_err_wrong_prices',
      'dir_err_other',
    ];

    String selectedKey = reasonKeys.first;
    final commentCtrl = TextEditingController();
    bool sending = false;

    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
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
                Text(
                  TranslationService.t('dir_report_error_title', lang),
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  TranslationService.t('dir_report_error_sub', lang),
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF64748B),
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
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFFEFF6FF)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active
                              ? const Color(0xFF2563EB)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            active
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 19,
                            color: active
                                ? const Color(0xFF2563EB)
                                : const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              label,
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight:
                                    active ? FontWeight.w700 : FontWeight.w500,
                                color: const Color(0xFF0F172A),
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
                  decoration: InputDecoration(
                    hintText:
                        TranslationService.t('dir_report_comment_hint', lang),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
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
                                reason: TranslationService.t(selectedKey, 'Русский'),
                                comment: commentCtrl.text,
                              );
                              if (ctx.mounted) Navigator.pop(ctx, true);
                            } catch (e) {
                              setSheetState(() => sending = false);
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text('Ошибка: $e'),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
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
                            TranslationService.t('dir_report_send_btn', lang),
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
        ),
      ),
    );

    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(TranslationService.t('dir_report_sent_ok', lang)),
          backgroundColor: const Color(0xFF10B981),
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
    bool submitting = false;

    final updated = await showModalBottomSheet<DirectoryItemModel>(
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
                '${TranslationService.t('dir_rate_sheet_prefix', lang)} «${_item.title}»',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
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
                decoration: InputDecoration(
                  hintText: TranslationService.t('dir_review_hint', lang),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          setSheetState(() => submitting = true);
                          try {
                            final name = StorageService.getString('user_name') ?? 'Пользователь';
                            final res = await DirectoryService.submitReview(
                              item: _item,
                              userId: uid,
                              userName: name,
                              rating: selectedRating,
                              comment: controller.text,
                            );
                            if (ctx.mounted) Navigator.pop(ctx, res);
                          } catch (e) {
                            setSheetState(() => submitting = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text('Не удалось отправить отзыв: $e'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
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
                            fontWeight: FontWeight.w700,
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
    final lang = Provider.of<AppConfigProvider>(context).language;
    final accent = _item.section.accentColor;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(
            child: Column(
              children: [
                _buildHeroHeader(),
                _buildSummaryCard(lang, accent),
              ],
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SliverTabBarDelegate(
              TabBar(
                controller: _tabController,
                labelColor: const Color(0xFF2563EB),
                unselectedLabelColor: const Color(0xFF64748B),
                indicatorColor: const Color(0xFF2563EB),
                indicatorWeight: 2.5,
                labelStyle: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                tabs: [
                  if (_hasCatalog) ...[
                    Tab(
                      text: TranslationService.t(
                        _isHotSprings ? 'dir_price_list' : 'dir_menu',
                        lang,
                      ),
                    ),
                    Tab(
                      text: TranslationService.t(
                        _isHotSprings ? 'dir_about_resort' : 'dir_about',
                        lang,
                      ),
                    ),
                  ] else
                    Tab(text: TranslationService.t('dir_services_info', lang)),
                  Tab(
                    text:
                        '${TranslationService.t('dir_reviews', lang)} (${_item.reviewsCount})',
                  ),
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
              _buildAboutTab(lang),
            ] else
              _buildAboutTab(lang),
            _buildReviewsTab(lang),
          ],
        ),
      ),
      bottomNavigationBar: _item.status == 'approved' && !_item.id.startsWith('default_')
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: _canShowChatButton
                    ? Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: () => _openRateSheet(lang),
                                icon: const Icon(
                                  Icons.star_rounded,
                                  size: 20,
                                  color: Color(0xFFF59E0B),
                                ),
                                label: Text(
                                  TranslationService.t('dir_rate_btn', lang),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF2563EB),
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: const Color(0xFFEFF6FF),
                                  side: const BorderSide(
                                      color: Color(0xFFDBEAFE)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: ElevatedButton.icon(
                                onPressed: () => _openInAppChat(lang),
                                icon: const Icon(
                                  Icons.chat_bubble_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  TranslationService.t('dir_chat_btn', lang),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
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
                        ],
                      )
                    : SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () => _openRateSheet(lang),
                          icon: const Icon(Icons.star_rounded, size: 20),
                          label: Text(
                            TranslationService.t('dir_rate_btn', lang),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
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
            )
          : null,
    );
  }

  Widget _buildHeroHeader() {
    final bool hasPhotos = _item.photos.isNotEmpty;
    final double headerHeight = hasPhotos ? 230 : 148;

    return Stack(
      children: [
        SizedBox(
          height: headerHeight,
          width: double.infinity,
          child: hasPhotos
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
        ),
        if (hasPhotos)
          Positioned(
            bottom: 32,
            right: 16,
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
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _item.photos.length > 1
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.photo_library_outlined,
                            size: 13,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_photoIndex + 1}/${_item.photos.length}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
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
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          left: 14,
          right: 14,
          child: Builder(
            builder: (ctx) {
              final config = ctx.watch<AppConfigProvider>();
              final lang = config.language;
              final isFav = config.isDirectoryFavorite(_item.id);
              return Row(
                children: [
                  _circleNavBtn(
                    Icons.arrow_back_ios_new_rounded,
                    () => Navigator.pop(ctx),
                  ),
                  const Spacer(),
                  if (_canEditItem) ...[
                    _circleNavBtn(
                      Icons.edit_outlined,
                      () => _openOwnerEdit(lang),
                    ),
                    const SizedBox(width: 6),
                  ],
                  _circleNavBtn(
                    isFav
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    () => config.toggleDirectoryFavorite(_item.id),
                    iconColor: isFav
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF0F172A),
                  ),
                  if (!_canEditItem && !_item.id.startsWith('default_')) ...[
                    const SizedBox(width: 6),
                    _circleNavBtn(
                      Icons.flag_outlined,
                      () => _openReportErrorSheet(lang),
                    ),
                  ],
                  const SizedBox(width: 6),
                  _circleNavBtn(Icons.share_outlined, _shareItem),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPastelBanner() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _item.section.gradientColors,
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Image.asset(
            _item.section.assetPath,
            height: 82,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Icon(
              _item.section.fallbackIcon,
              size: 56,
              color: _item.section.accentColor,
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
          width: 40,
          height: 40,
          child: Icon(icon,
              size: 19, color: iconColor ?? const Color(0xFF0F172A)),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(String lang, Color accent) {
    final String phone = _item.phone.trim();
    final String whatsapp = _item.whatsapp.trim();
    final String query2Gis = '${_item.city} ${_item.address} ${_item.title}'.trim();

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      transform: Matrix4.translationValues(0, -18, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        _item.title,
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    if (_item.isVerified) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.verified_rounded,
                          size: 19, color: Color(0xFF2563EB)),
                    ],
                  ],
                ),
              ),
              if (_item.is24Hours || _item.workingHours.isNotEmpty) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 108),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFF16A34A),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _item.is24Hours
                                      ? '24/7'
                                      : TranslationService.t(
                                          'dir_open_now', lang),
                                  maxLines: 1,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF15803D),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!_item.is24Hours && _item.workingHours.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          _item.workingHours,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star_rounded,
                      size: 17, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 3),
                  Text(
                    _item.reviewsCount > 0
                        ? _item.ratingAvg.toStringAsFixed(1)
                        : TranslationService.t('dir_new_badge', lang),
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  if (_item.reviewsCount > 0) ...[
                    const SizedBox(width: 3),
                    Text(
                      '(${_item.reviewsCount})',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              ),
              if (_item.subCategory.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: _item.section.gradientColors.first,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    TranslationService.translateDirectorySubCategory(
                        _item.subCategory, lang),
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              if (_item.deliveryType != 'none')
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.delivery_dining_rounded,
                        size: 13.5,
                        color: Color(0xFF059669),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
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
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF059669),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (_item.address.isNotEmpty || _item.city.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 16, color: Color(0xFF64748B)),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    _item.address.isNotEmpty
                        ? '${_item.city}, ${_item.address}'
                        : _item.city,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: const Color(0xFF475569),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              if (whatsapp.isNotEmpty) ...[
                Expanded(
                  child: _pastelActionButton(
                    icon: Icons.chat_rounded,
                    label: TranslationService.t('dir_whatsapp', lang),
                    bg: const Color(0xFFE7F8EE),
                    iconColor: const Color(0xFF16A34A),
                    textColor: const Color(0xFF0F172A),
                    onTap: () => DirectoryActionHelpers.openWhatsApp(
                      context,
                      whatsapp,
                      title: _item.title,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (phone.isNotEmpty) ...[
                Expanded(
                  child: _pastelActionButton(
                    icon: Icons.call_rounded,
                    label: TranslationService.t('dir_call', lang),
                    bg: const Color(0xFFEBF3FF),
                    iconColor: const Color(0xFF2563EB),
                    textColor: const Color(0xFF0F172A),
                    onTap: () =>
                        DirectoryActionHelpers.callPhone(context, phone),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (_item.address.isNotEmpty || _item.twoGisUrl.isNotEmpty)
                Expanded(
                  child: _pastelActionButton(
                    icon: Icons.location_on_rounded,
                    label: TranslationService.t('dir_2gis', lang),
                    bg: const Color(0xFFEBF3FF),
                    iconColor: const Color(0xFF2563EB),
                    textColor: const Color(0xFF0F172A),
                    onTap: () => DirectoryActionHelpers.open2Gis(
                      context,
                      customUrl: _item.twoGisUrl,
                      query: query2Gis,
                    ),
                  ),
                ),
            ],
          ),
        ],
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
              _isHotSprings ? 'dir_price_not_added' : 'dir_menu_not_added',
              lang,
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFF64748B),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
                  selectedColor: const Color(0xFF2563EB),
                  backgroundColor: Colors.white,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : const Color(0xFF334155),
                  ),
                  side: BorderSide(
                    color: selected
                        ? const Color(0xFF2563EB)
                        : const Color(0xFFE2E8F0),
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
              _isHotSprings
                  ? Icons.hot_tub_rounded
                  : Icons.restaurant_rounded,
              size: 19,
              color: _isHotSprings
                  ? const Color(0xFF0891B2)
                  : const Color(0xFF0F172A),
            ),
            const SizedBox(width: 7),
            Text(
              TranslationService.t(
                _isHotSprings ? 'dir_price_list' : 'dir_menu',
                lang,
              ),
              style: GoogleFonts.inter(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${items.length}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF2563EB),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 222,
          ),
          itemBuilder: (context, index) {
            final dish = items[index];
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFF1F5F9)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openDishDetailSheet(dish, lang),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(18),
                        ),
                        child: SizedBox(
                          height: 112,
                          width: double.infinity,
                          child: dish.photoUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: dish.photoUrl,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => Container(
                                    color: _isHotSprings
                                        ? const Color(0xFFE0F7FA)
                                        : const Color(0xFFFFF6E5),
                                  ),
                                  errorWidget: (_, __, ___) =>
                                      _buildGridMediaPlaceholder(),
                                )
                              : _buildGridMediaPlaceholder(),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dish.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                  height: 1.18,
                                ),
                              ),
                              if (dish.description.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  dish.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                              const Spacer(),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  DirectoryActionHelpers.formatTenge(
                                    dish.price,
                                  ),
                                  style: GoogleFonts.inter(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xFF2563EB),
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
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _openDishDetailSheet(
    DirectoryMenuItem dish,
    String lang,
  ) async {
    AppHaptics.light();
    final priceText = DirectoryActionHelpers.formatTenge(dish.price);
    final hasContact =
        _item.whatsapp.trim().isNotEmpty || _item.phone.trim().isNotEmpty;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(ctx).padding.bottom + 20,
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
              const SizedBox(height: 14),
              if (dish.photoUrl.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    AppHaptics.light();
                    DirectoryPhotoViewer.openUrls(
                      ctx,
                      [dish.photoUrl],
                      title: dish.name,
                      subtitle: priceText,
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Stack(
                      children: [
                        SizedBox(
                          height: 220,
                          width: double.infinity,
                          child: CachedNetworkImage(
                            imageUrl: dish.photoUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: const Color(0xFFFFF6E5),
                            ),
                            errorWidget: (_, __, ___) => Container(
                              color: _isHotSprings
                                  ? const Color(0xFFE0F7FA)
                                  : const Color(0xFFFFF6E5),
                              child: Icon(
                                _isHotSprings
                                    ? Icons.hot_tub_rounded
                                    : Icons.restaurant_menu_rounded,
                                size: 42,
                                color: _isHotSprings
                                    ? const Color(0xFF0891B2)
                                    : const Color(0xFFEA580C),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 10,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.fullscreen_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Container(
                  height: 96,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: _isHotSprings
                          ? const [Color(0xFFE0F7FA), Color(0xFFB2EBF2)]
                          : const [Color(0xFFFFF6E5), Color(0xFFFFDFB0)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(
                    child: Icon(
                      _isHotSprings
                          ? Icons.hot_tub_rounded
                          : Icons.restaurant_menu_rounded,
                      size: 38,
                      color: _isHotSprings
                          ? const Color(0xFF0891B2)
                          : const Color(0xFFEA580C),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFED7AA)),
                      ),
                      child: Text(
                        TranslationService.translateDirectorySubCategory(
                          dish.category,
                          lang,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFC2410C),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    priceText,
                    style: GoogleFonts.inter(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                dish.name,
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      TranslationService.t(
                        _isHotSprings
                            ? 'dir_price_about_title'
                            : 'dir_dish_about_title',
                        lang,
                      ),
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      dish.description.trim().isNotEmpty
                          ? dish.description.trim()
                          : TranslationService.t(
                              _isHotSprings
                                  ? 'dir_price_no_desc'
                                  : 'dir_dish_no_desc',
                              lang,
                            ),
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        height: 1.45,
                        fontStyle: dish.description.trim().isNotEmpty
                            ? FontStyle.normal
                            : FontStyle.italic,
                        color: dish.description.trim().isNotEmpty
                            ? const Color(0xFF334155)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
              if (_canEditItem) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _editDishDirectly(
                        dish,
                        lang,
                        focusDescription: dish.description.trim().isEmpty,
                      );
                    },
                    icon: const Icon(Icons.edit_note_rounded, size: 20),
                    label: Text(
                      TranslationService.t(
                        dish.description.trim().isEmpty
                            ? 'dir_dish_add_desc_btn'
                            : (_isHotSprings
                                ? 'dir_price_edit_btn'
                                : 'dir_dish_edit_btn'),
                        lang,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF2563EB),
                      backgroundColor: const Color(0xFFEFF6FF),
                      side: const BorderSide(color: Color(0xFFDBEAFE)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
              if (hasContact) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (_item.whatsapp.trim().isNotEmpty)
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              DirectoryActionHelpers.openWhatsApp(
                                ctx,
                                _item.whatsapp,
                                customMessage: _isHotSprings
                                    ? 'Здравствуйте! Хочу забронировать «${dish.name}» ($priceText) в «${_item.title}».'
                                    : 'Здравствуйте! Хочу уточнить по блюду «${dish.name}» ($priceText) в «${_item.title}».',
                              );
                            },
                            icon: const Icon(Icons.chat_rounded, size: 17),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                TranslationService.t(
                                  _isHotSprings
                                      ? 'dir_price_book_wa'
                                      : 'dir_dish_order_wa',
                                  lang,
                                ),
                                maxLines: 1,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_item.whatsapp.trim().isNotEmpty &&
                        _item.phone.trim().isNotEmpty)
                      const SizedBox(width: 8),
                    if (_item.phone.trim().isNotEmpty)
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: ElevatedButton.icon(
                            onPressed: () => DirectoryActionHelpers.callPhone(
                              ctx,
                              _item.phone,
                            ),
                            icon: const Icon(Icons.call_rounded, size: 17),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                TranslationService.t('dir_call', lang),
                                maxLines: 1,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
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
      isHotSprings: _isHotSprings,
    );
    if (draft == null || !mounted) return;
    final uid = UserService.currentUid;
    if (uid == null) return;

    try {
      String photoUrl = draft.item.photoUrl;
      if (draft.localPhoto != null) {
        final uploaded = await DirectoryService.uploadDirectoryPhoto(
          draft.localPhoto!,
          uid,
          isMenuPhoto: true,
        );
        if (uploaded != null) photoUrl = uploaded;
      } else if (draft.photoRemoved) {
        photoUrl = '';
      }

      final updatedDish = draft.item.copyWith(photoUrl: photoUrl);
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
      setState(() => _item = updatedItem);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            TranslationService.t(
              _isAdmin
                  ? (_isHotSprings ? 'dir_price_saved' : 'dir_dish_saved')
                  : 'dir_edit_sent_success',
              lang,
            ),
          ),
          backgroundColor: const Color(0xFF10B981),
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

  Widget _pastelActionButton({
    required IconData icon,
    required String label,
    required Color bg,
    required Color iconColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 5),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: textColor,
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

  Widget _buildGridMediaPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _isHotSprings
              ? const [Color(0xFFE0F7FA), Color(0xFFB2EBF2)]
              : const [Color(0xFFFFF6E5), Color(0xFFFFDFB0)],
        ),
      ),
      child: Center(
        child: Icon(
          _isHotSprings
              ? Icons.hot_tub_rounded
              : Icons.restaurant_menu_rounded,
          color: _isHotSprings
              ? const Color(0xFF0891B2)
              : const Color(0xFFEA580C),
          size: 34,
        ),
      ),
    );
  }

  Widget _buildAboutTab(String lang) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        if (_item.paymentMethods.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.payments_outlined,
                      size: 18,
                      color: Color(0xFF059669),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        TranslationService.t('dir_payment_label', lang),
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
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
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFA7F3D0),
                            ),
                          ),
                          child: Text(
                            TranslationService.translateDirectorySubCategory(
                              method,
                              lang,
                            ),
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF047857),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (_item.tags.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  TranslationService.t('dir_services_tags_title', lang),
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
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
                              horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            TranslationService.translateDirectorySubCategory(
                                tag, lang),
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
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
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                TranslationService.t('dir_desc_contacts_title', lang),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 10),
              if (_item.description.isNotEmpty) ...[
                Text(
                  _item.description,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    height: 1.45,
                    color: const Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (_item.phone.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.phone_outlined,
                      color: Color(0xFF2563EB)),
                  title: Text(
                    _item.phone,
                    style: GoogleFonts.inter(
                        fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    onPressed: () => DirectoryActionHelpers.copyText(
                      context,
                      _item.phone,
                      TranslationService.t('dir_phone_copied', lang),
                    ),
                  ),
                ),
              if (_item.workingHours.isNotEmpty || _item.is24Hours)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.access_time_rounded,
                      color: Color(0xFF059669)),
                  title: Text(
                    _item.is24Hours
                        ? TranslationService.t('dir_open_247', lang)
                        : _item.workingHours,
                    style: GoogleFonts.inter(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              if (_item.deliveryType != 'none')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.delivery_dining_rounded,
                      color: Color(0xFF059669)),
                  title: Text(
                    '${TranslationService.t('dir_delivery_label', lang)}: ${TranslationService.translateDeliveryLabel(_item.deliveryType, lang)}',
                    style: GoogleFonts.inter(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              if (_item.address.isNotEmpty || _item.twoGisUrl.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  onTap: () => DirectoryActionHelpers.open2Gis(
                    context,
                    customUrl: _item.twoGisUrl,
                    query: '${_item.city} ${_item.address} ${_item.title}'.trim(),
                  ),
                  leading: const Icon(Icons.location_on_outlined,
                      color: Color(0xFFEA580C)),
                  title: Text(
                    _item.address.isNotEmpty
                        ? '${_item.city}, ${_item.address}'
                        : TranslationService.t('dir_open_2gis_link', lang),
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _item.twoGisUrl.isNotEmpty
                          ? const Color(0xFF2563EB)
                          : const Color(0xFF0F172A),
                    ),
                  ),
                  subtitle: _item.twoGisUrl.isNotEmpty
                      ? Text(
                          TranslationService.t('dir_open_2gis_link', lang),
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFF2563EB),
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : null,
                  trailing: const Icon(Icons.open_in_new_rounded,
                      size: 17, color: Color(0xFF2563EB)),
                ),
              if (_item.instagramUrl.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  onTap: () => DirectoryActionHelpers.openInstagram(
                    context,
                    _item.instagramUrl,
                  ),
                  leading: const Icon(Icons.camera_alt_outlined,
                      color: Color(0xFFE1306C)),
                  title: Text(
                    TranslationService.t('dir_open_instagram', lang),
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  subtitle: Text(
                    _item.instagramUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded,
                      size: 17, color: Color(0xFF2563EB)),
                ),
              if (_item.tiktokUrl.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  onTap: () => DirectoryActionHelpers.openTikTok(
                    context,
                    _item.tiktokUrl,
                  ),
                  leading: const Icon(Icons.music_note_rounded,
                      color: Color(0xFF0F172A)),
                  title: Text(
                    TranslationService.t('dir_open_tiktok', lang),
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  subtitle: Text(
                    _item.tiktokUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded,
                      size: 17, color: Color(0xFF2563EB)),
                ),
            ],
          ),
        ),
        if (_item.authorId != UserService.currentUid &&
            !_item.id.startsWith('default_')) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _openReportErrorSheet(lang),
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: Text(
              TranslationService.t('dir_report_error_btn', lang),
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF64748B),
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFE2E8F0)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReviewsTab(String lang) {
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
              Text(TranslationService.t('dir_reviews_load_err', lang)),
              TextButton(
                onPressed: _loadReviews,
                child: Text(TranslationService.t('try_again', lang)),
              ),
            ],
          ),
        ),
      );
    }
    if (_reviews.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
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
                  color: const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                TranslationService.t('dir_no_reviews_sub', lang),
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                    fontSize: 13, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      itemCount: _reviews.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final rev = _reviews[index];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xFFEFF6FF),
                    child: Text(
                      rev.userName.isNotEmpty
                          ? rev.userName[0].toUpperCase()
                          : 'П',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF2563EB),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      rev.userName,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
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
                const SizedBox(height: 8),
                Text(
                  rev.comment,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    height: 1.4,
                    color: const Color(0xFF334155),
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
      color: Colors.white,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) => false;
}
