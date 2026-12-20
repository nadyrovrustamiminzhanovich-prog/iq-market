import 'dart:io';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:iqmarket/screens/chat_screen.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:iqmarket/services/analytics_service.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:iqmarket/models/review_model.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/services/review_service.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/screens/seller_profile_screen.dart';
import 'package:iqmarket/screens/leave_review_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:iqmarket/widgets/secure_image_viewer.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:iqmarket/services/ad_share_service.dart';
import 'package:iqmarket/screens/post_ad_screen.dart';
import 'package:iqmarket/widgets/product_details/report_ad_sheet.dart';
import 'package:iqmarket/widgets/auth_gate_bottom_sheet.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/widgets/phone_required_bottom_sheet.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/device_identity_service.dart';
import 'package:iqmarket/widgets/product_details/fullscreen_media_gallery.dart';
import 'package:iqmarket/widgets/product/product_status_banners.dart';
import 'package:iqmarket/widgets/product/product_reviews_section.dart';
import 'package:iqmarket/widgets/product/product_specs_section.dart';
import 'package:iqmarket/widgets/product/product_seller_card.dart';
import 'package:iqmarket/widgets/product/product_bottom_bar.dart';
import 'package:iqmarket/widgets/product/product_bargain_sheet.dart';
import 'package:iqmarket/widgets/product/product_admin_moderation_sheet.dart';
import 'package:iqmarket/widgets/product/product_media_carousel.dart';
import 'package:iqmarket/widgets/product/product_main_info_section.dart';
import 'package:iqmarket/widgets/admin/ad_viewers_sheet.dart';




class ProductDetailsScreen extends StatefulWidget {
  final AdModel ad;
  final Function(String adId) onReport;
  final String lang;
  final String? heroPrefix;
  final bool isPreview;

  const ProductDetailsScreen({
    super.key,
    required this.ad,
    required this.onReport,
    required this.lang,
    this.heroPrefix,
    this.isPreview = false,
  });

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> with WidgetsBindingObserver, RouteAware {
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isVideoPlaying = false;
  bool _isVideoLoading = false;
  Future<VideoPlayerController?>? _videoInitFuture;
  UserModel? _seller;
  UserModel? _currentUser;
  AdModel? _updatedAd;
  bool _isDeleted = false;
  bool _didSubscribeRouteObserver = false;
  StreamSubscription<DocumentSnapshot>? _adSubscription;
  StreamSubscription<DocumentSnapshot>? _statsSubscription;
  int _statsViewsCount = 0;
  bool _isSharing = false;
  final GlobalKey _shareButtonKey = GlobalKey();

  bool get _isAdmin {
    if (FirebaseAuth.instance.currentUser == null) return false;
    if (_currentUser != null) return _currentUser!.accountType == 'admin';
    return StorageService.getString('account_type') == 'admin';
  }
  late final Stream<List<ReviewModel>> _reviewsStream = widget.isPreview
      ? Stream.value(<ReviewModel>[])
      : ReviewService.getAdReviewsStream(widget.ad.id);
  bool _suppressNextRouteAwarePause = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Видео НЕ инициализируется при открытии объявления (Lazy Load):
    // байты из Storage начинают качаться только по нажатию Play, чтобы не
    // сжигать лимит скачивания на просмотрах, где до видео даже не дошли.

    if (!widget.isPreview) {
      _fetchSeller();
      AnalyticsService.logAdView(widget.ad.id, widget.ad.title);
      _incrementViewCount();

      // Слушаем изменения документа объявления в реальном времени (просмотры сразу обновляются у админа)
      _adSubscription = FirebaseFirestore.instance.collection('ads').doc(widget.ad.id).snapshots().listen((snap) {
        if (snap.exists && mounted) {
          final data = snap.data();
          if (data != null) {
            final int freshViews = (data['views'] as num?)?.toInt() ?? 0;
            if (_updatedAd == null || _updatedAd!.views != freshViews) {
              setState(() {
                _updatedAd = AdModel.fromMap(data, snap.id);
              });
            }
          }
        }
      });

      if (_isAdmin) {
        _subscribeAdminStats();
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Подписка на RouteAware — нужен ModalRoute, доступен только начиная
    // отсюда (не в initState). Ловим didPushNext: поверх экрана объявления
    // открыли другой экран (чат, профиль продавца и т.д.) — ставим видео на
    // паузу, а не даём играть невидимым фоном.
    final route = ModalRoute.of(context);
    if (!_didSubscribeRouteObserver && route is PageRoute) {
      AnalyticsService.routeObserver.subscribe(this, route);
      _didSubscribeRouteObserver = true;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Сворачивание приложения / блокировка экрана — паузим видео, чтобы
    // не играло в фоне, пока пользователь ушёл из приложения.
    if (state != AppLifecycleState.resumed) {
      _pauseVideoIfPlaying();
    }
  }

  @override
  void didPushNext() {
    if (_suppressNextRouteAwarePause) {
      _suppressNextRouteAwarePause = false;
      return;
    }
    _pauseVideoIfPlaying();
  }

  void _pauseVideoIfPlaying() {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized || !controller.value.isPlaying) return;
    controller.pause();
    if (mounted) setState(() => _isVideoPlaying = false);
  }

  void _subscribeAdminStats() {
    if (_statsSubscription != null) return;
    _statsSubscription = FirebaseFirestore.instance
        .collection('ads')
        .doc(widget.ad.id)
        .collection('stats')
        .doc('counters')
        .snapshots()
        .listen((snap) {
      if (!snap.exists || !mounted) return;
      final data = snap.data();
      final int freshStatsViews = (data?['viewsCount'] as num?)?.toInt() ?? 0;
      if (freshStatsViews != _statsViewsCount) {
        setState(() {
          _statsViewsCount = freshStatsViews;
        });
      }
    }, onError: (e) {
      debugPrint('[ProductDetails] Admin stats stream error: $e');
    });
  }

  Future<void> _fallbackIncrementViewsInFirestore(String localKey) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    if (StorageService.getBool(localKey)) return;
    try {
      await FirebaseFirestore.instance
          .collection('ads')
          .doc(widget.ad.id)
          .update({'views': FieldValue.increment(1)});
      await StorageService.setBool(localKey, true);
      try {
        final installId = await DeviceIdentityService.getInstallId();
        await FirebaseFirestore.instance
            .collection('viewLogs')
            .doc('${uid}_${widget.ad.id}')
            .set({
          'listingId': widget.ad.id,
          'userId': uid,
          'viewerId': installId,
          'firstViewedAt': FieldValue.serverTimestamp(),
        });
      } catch (logErr) {
        debugPrint('[ProductDetails] Fallback viewLog write failed: $logErr');
      }
    } catch (fallbackErr) {
      debugPrint('[ProductDetails] Fallback view increment failed: $fallbackErr');
    }
  }

  void _incrementViewCount() async {
    final String localKey = 'viewed_ad_${widget.ad.id}';
    final bool alreadyCountedLocally = StorageService.getBool(localKey);
    try {
      final installId = await DeviceIdentityService.getInstallId();
      final res = await FirebaseFunctions.instance
          .httpsCallable('incrementViewCount')
          .call({'listingId': widget.ad.id, 'viewerId': installId});

      final dynamic rawData = res.data;
      if (rawData is Map && rawData['views'] != null && mounted) {
        final int freshViews = (rawData['views'] as num).toInt();
        await StorageService.setBool(localKey, true);
        final baseAd = _updatedAd ?? widget.ad;
        if (baseAd.views != freshViews) {
          setState(() {
            _updatedAd = baseAd.copyWith(views: freshViews);
          });
        }
      } else if (rawData is Map && rawData['success'] == true && !alreadyCountedLocally) {
        // Совместимость со старой Cloud Function, которая инкрементировала только stats/counters
        await _fallbackIncrementViewsInFirestore(localKey);
      }
    } catch (e) {
      debugPrint('Error incrementing view count: $e');
      if (!alreadyCountedLocally) {
        await _fallbackIncrementViewsInFirestore(localKey);
      }
    }
  }

  void _incrementCallCount() async {
    if (FirebaseAuth.instance.currentUser == null) return;
    try {
      await FirebaseFunctions.instance
          .httpsCallable('incrementCallCount')
          .call({'listingId': widget.ad.id});
    } catch (e) {
      debugPrint('Error incrementing call count: $e');
    }
  }

  Future<void> _fetchSeller() async {
    final seller = await UserService.getUserById(widget.ad.userId);
    final current = await UserService.getUserById(FirebaseAuth.instance.currentUser?.uid ?? '');
    if (mounted) {
      setState(() {
        _seller = seller;
        _currentUser = current;
      });
      if (_isAdmin) {
        _subscribeAdminStats();
      }
    }
  }

  Future<void> _refreshAd() async {
    final freshAd = await AdService.getAdById(_updatedAd?.id ?? widget.ad.id);
    if (freshAd != null && mounted) {
      final oldVideoUrl = _updatedAd?.videoUrl ?? widget.ad.videoUrl;
      if (freshAd.videoUrl != oldVideoUrl) {
        if (_videoController != null) {
          try {
            await _videoController!.pause();
          } catch (e) { debugPrint('[ProductDetails] Video pause error: $e'); }
          try {
            await _videoController!.dispose();
          } catch (e) { debugPrint('[ProductDetails] Video dispose error: $e'); }
          _videoController = null;
          _isVideoInitialized = false;
          _isVideoPlaying = false;
          _isVideoLoading = false;
          _videoInitFuture = null;
        }
      }
      setState(() {
        _updatedAd = freshAd;
      });
    } else if (freshAd == null && mounted) {
      // Документ объявления больше не существует (например, удалено
      // админом, пока владелец был на экране редактирования) — раньше это
      // молча игнорировалось: экран оставался на устаревших данных с
      // рабочими на вид кнопками/иконками редактирования.
      setState(() {
        _isDeleted = true;
      });
    }
  }

  void _handleReport() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('auth_report_prompt', widget.lang),
      );
      return;
    }

    // Проверяем, отправлял ли пользователь уже жалобу на это объявление
    try {
      final docId = '${currentUser.uid}_${widget.ad.id}';
      final existingDoc = await FirebaseFirestore.instance.collection('reports').doc(docId).get();
      if (existingDoc.exists) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(TranslationService.t('report_already_sent', widget.lang)),
              backgroundColor: Colors.orangeAccent,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          );
        }
        return;
      }
    } catch (e) {
      debugPrint('Error checking existing report: $e');
    }

    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (modalContext) => ReportAdSheetContent(
        adId: widget.ad.id,
        adTitle: widget.ad.title,
        reportedUserId: widget.ad.userId,
        lang: widget.lang,
      ),
    );

    if (result == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(TranslationService.t('report_sent_success', widget.lang)),
          backgroundColor: const Color(0xFF16A879),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
    }
  }

  Future<VideoPlayerController?> _ensureVideoInitialized({bool autoplay = false}) async {
    if (_videoController != null && _isVideoInitialized) {
      if (autoplay && !_videoController!.value.isPlaying) {
        await _videoController!.play();
        if (mounted) setState(() => _isVideoPlaying = true);
      }
      return _videoController;
    }
    if (_videoInitFuture != null) {
      final ctrl = await _videoInitFuture!;
      if (autoplay && ctrl != null && ctrl.value.isInitialized && !ctrl.value.isPlaying && mounted) {
        await ctrl.play();
        setState(() => _isVideoPlaying = true);
      }
      return ctrl;
    }

    final String videoPath = (_updatedAd ?? widget.ad).videoUrl ?? '';
    if (videoPath.isEmpty) return null;

    final future = () async {
      if (mounted) setState(() => _isVideoLoading = true);
      VideoPlayerController? controller;
      try {
        // Опубликованные объявления хранят videoUrl как http-ссылку на Storage;
        // локальный путь встречается только в режиме предпросмотра (ещё не залито).
        controller = videoPath.startsWith('http')
            ? VideoPlayerController.networkUrl(Uri.parse(videoPath))
            : VideoPlayerController.file(File(videoPath));
        await controller.initialize();
        if (!mounted) {
          await controller.dispose();
          return null;
        }
        await controller.setLooping(true);
        _videoController = controller;
        _isVideoInitialized = true;
        if (autoplay) {
          await controller.play();
          _isVideoPlaying = true;
        }
        if (mounted) setState(() => _isVideoLoading = false);
        return controller;
      } catch (e) {
        debugPrint('Video init error: $e');
        await controller?.dispose();
        if (mounted) {
          setState(() {
            _videoController = null;
            _isVideoInitialized = false;
            _isVideoPlaying = false;
            _isVideoLoading = false;
          });
        }
        return null;
      } finally {
        _videoInitFuture = null;
      }
    }();

    _videoInitFuture = future;
    return future;
  }

  Future<void> _handleToggleVideo() async {
    if (_isVideoLoading) return;
    if (!_isVideoInitialized || _videoController == null) {
      await _ensureVideoInitialized(autoplay: true);
      return;
    }
    if (_videoController!.value.isPlaying) {
      await _videoController!.pause();
      if (mounted) setState(() => _isVideoPlaying = false);
    } else {
      await _videoController!.play();
      if (mounted) setState(() => _isVideoPlaying = true);
    }
  }

  /// Единая точка входа в полноэкранный просмотр — и для тапа по фото, и для
  /// кнопки-разворота на видео-слайде.
  void _openFullscreenMedia(int initialIndex, {bool autoplayVideo = false}) {
    final ad = _updatedAd ?? widget.ad;
    final images = ad.images;
    final hasVideo = ad.videoUrl != null && ad.videoUrl!.isNotEmpty;

    if (autoplayVideo && hasVideo && _isVideoInitialized && _videoController != null) {
      _videoController!.play();
      setState(() { _isVideoPlaying = true; });
    }

    // Этот Navigator.push тоже вызовет didPushNext у RouteObserver — если мы
    // только что сами запустили видео этим переходом, гасить его не нужно.
    if (autoplayVideo) _suppressNextRouteAwarePause = true;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullscreenMediaGallery(
          images: images,
          videoUrl: ad.videoUrl,
          videoController: _videoController,
          isVideoInitialized: _isVideoInitialized,
          autoplayVideo: autoplayVideo,
          onLoadVideo: hasVideo ? () => _ensureVideoInitialized(autoplay: true) : null,
          initialIndex: initialIndex,
          imageBuilder: (url) => _buildImage(url, fit: BoxFit.contain),
        ),
      ),
    ).then((_) {
      if (mounted && _videoController != null) {
        setState(() {
          _isVideoPlaying = _videoController!.value.isPlaying;
        });
      }
    });
  }

  Widget _buildImage(String url, {BoxFit fit = BoxFit.cover, Color? backgroundColor}) {
    Widget img;
    if (url.isEmpty || !url.startsWith('http')) {
      if (url.startsWith('/') || url.startsWith('file')) {
        img = Image.file(File(url), fit: fit);
      } else {
        img = Container(color: const Color(0xFFF1F5F9), child: const Center(child: Icon(Icons.image_not_supported_rounded, color: Colors.grey)));
      }
    } else {
      img = CachedNetworkImage(
        imageUrl: url, 
        fit: fit, 
        memCacheWidth: 800,
        placeholder: (context, url) => Container(color: const Color(0xFFF1F5F9), child: const Center(child: CircularProgressIndicator())),
        errorWidget: (context, url, error) => const Icon(Icons.image_not_supported_rounded, color: Colors.grey),
      );
    }

    if (backgroundColor != null) {
      return Container(
        color: backgroundColor,
        child: Center(child: img),
      );
    }
    return img;
  }

  @override
  void dispose() {
    _adSubscription?.cancel();
    _statsSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    AnalyticsService.routeObserver.unsubscribe(this);
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _shareAd() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    Rect? shareOrigin;
    try {
      final box = _shareButtonKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize && !box.size.isEmpty) {
        shareOrigin = box.localToGlobal(Offset.zero) & box.size;
      }
      await AdShareService.shareAd(
        ad: _updatedAd ?? widget.ad,
        lang: widget.lang,
        sharePositionOrigin: shareOrigin,
      );
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }


  @override
  Widget build(BuildContext context) {
    final ad = _updatedAd ?? widget.ad;
    final images = ad.images;

    final isLostFound = ad.category == 'Бюро находок';
    final isFree = !isLostFound && ad.category == 'Отдам даром';

    // Объявление считается архивным, если status != 'active' или active == false
    final bool isArchived = ad.status != 'active' || !ad.active;
    // UserService.currentUid читает FirebaseAuth синхронно, без ожидания
    // Firestore-запроса _fetchSeller(). Раньше isMyAd держался на _currentUser
    // (заполняется ТОЛЬКО после await UserService.getUserById), поэтому на
    // первом кадре _currentUser==null, isMyAd==false — кнопки "позвонить",
    // "написать", "предложить цену", "оставить отзыв", "пожаловаться" на
    // СВОЁМ объявлении на миг отрисовывались как для чужого, и пропадали
    // только когда запрос долетал до сервера.
    final bool isMyAd = UserService.currentUid == ad.userId;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.of(context).maybePop();
      },
      child: Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: MediaQuery.of(context).size.height * 0.56,
            pinned: true,
            backgroundColor: Colors.white,
            elevation: 0,
            leading: _backButton(),
            actions: [
              AbsorbPointer(
                absorbing: widget.isPreview,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _shareButton(),
                    if (UserService.currentUid != ad.userId) ...[
                      const SizedBox(width: 8),
                      _favoriteButton(),
                    ],
                    if ((_isAdmin || ad.userId == UserService.currentUid) && !_isDeleted) ...[
                      const SizedBox(width: 8),
                      _circleButton(Icons.edit_outlined, () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (ctx) => PostAdScreen(lang: widget.lang, initialAd: ad)));
                        await _refreshAd();
                      }),
                      const SizedBox(width: 8),
                      _circleButton(Icons.delete_outline_rounded, () => _handleDeleteAd()),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
            ],


            flexibleSpace: FlexibleSpaceBar(
              background: ProductMediaCarousel(
                images: images,
                videoUrl: ad.videoUrl,
                videoController: _videoController,
                isVideoInitialized: _isVideoInitialized,
                isVideoPlaying: _isVideoPlaying,
                isVideoLoading: _isVideoLoading,
                videoDurationSeconds: ad.videoDurationSeconds,
                onToggleVideo: _handleToggleVideo,
                onVideoSlideLeft: _pauseVideoIfPlaying,
                onOpenFullscreenMedia: (index, {bool autoplayVideo = false}) =>
                    _openFullscreenMedia(index, autoplayVideo: autoplayVideo),
                heroTag: '${widget.heroPrefix ?? ''}ad-image-${widget.ad.id}',
                lang: widget.lang,
                isPreview: widget.isPreview,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: AbsorbPointer(
              absorbing: widget.isPreview,
              child: Column(
                children: [
                  // ── Архивный баннер (показывается сверху, если объявление в архиве) ──
                  if (isArchived) _buildArchivedBanner(ad: ad, isMyAd: isMyAd),
                  ProductMainInfoSection(
                    ad: ad,
                    updatedAd: _isAdmin && _statsViewsCount > ad.views
                        ? ad.copyWith(views: math.max(ad.views, _statsViewsCount))
                        : _updatedAd,
                    isFree: isFree,
                    isMyAd: isMyAd,
                    isArchived: isArchived,
                    isAdmin: _isAdmin,
                    lang: widget.lang,
                    onBargainTap: _showBargainDialog,
                    onViewsTap: _isAdmin
                        ? () => AdViewersSheet.show(
                              context,
                              ad: _isAdmin && _statsViewsCount > ad.views
                                  ? ad.copyWith(views: math.max(ad.views, _statsViewsCount))
                                  : ad,
                              lang: widget.lang,
                            )
                        : null,
                    formatDate: _formatFullDate,
                  ),
                  const SizedBox(height: 10),
                  if (widget.ad.extraFields != null && widget.ad.extraFields!.isNotEmpty) _buildSpecsSection(),
                  const SizedBox(height: 10),
                  _buildSellerCard(),
                  const SizedBox(height: 10),
                  _buildReviewsSection(isArchived: isArchived),
                  const SizedBox(height: 10),
                  // Кнопка «Пожаловаться» — только для активных объявлений
                  if (UserService.currentUid != ad.userId && !isArchived) _buildReportButton(),
                  const SizedBox(height: 70),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: AbsorbPointer(
        absorbing: widget.isPreview,
        child: _buildBottomBar(),
      ),
      ),
    );
  }

  Widget _buildReviewsSection({bool isArchived = false}) {
    return ProductReviewsSection(
      reviewsStream: _reviewsStream,
      ad: widget.ad,
      seller: _seller,
      lang: widget.lang,
      isArchived: isArchived,
      isAdmin: _isAdmin,
      onDeleteReview: _confirmDeleteReview,
      onImageTap: _showFullScreenImage,
      onLeaveReview: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => LeaveReviewScreen(ad: widget.ad)),
      ),
    );
  }

  void _showFullScreenImage(String url) {
    if (url.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SecureImageViewerScreen(
          imageUrl: url,
          heroTag: 'product_image_$url',
        ),
      ),
    );
  }

  Widget _buildArchivedBanner({required AdModel ad, required bool isMyAd}) {
    return ProductStatusBanners(ad: ad, isMyAd: isMyAd, lang: widget.lang);
  }

  Widget _buildSellerCard() => ProductSellerCard(
        ad: widget.ad,
        seller: _seller,
        lang: widget.lang,
        onTap: () {
          if (_seller != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => SellerProfileScreen(
                  seller: widget.ad,
                  lang: widget.lang,
                  sellerAds: const [],
                  initialSeller: _seller,
                ),
              ),
            );
          }
        },
      );

  Widget _buildReportButton() => Container(
        width: double.infinity,
        color: Colors.white,
        child: TextButton.icon(
          onPressed: _handleReport,
          icon: const Icon(Icons.report_gmailerrorred_rounded, color: Colors.red),
          label: Text(
            TranslationService.t('report_ad', widget.lang),
            style: GoogleFonts.inter(color: Colors.red, fontWeight: FontWeight.w700),
          ),
          style: TextButton.styleFrom(padding: const EdgeInsets.all(20)),
        ),
      );

  Widget _buildSpecsSection() => ProductSpecsSection(ad: widget.ad, lang: widget.lang);


  Widget _buildBottomBar() {
    final ad = _updatedAd ?? widget.ad;
    return ProductBottomBar(
      ad: ad,
      isDeleted: _isDeleted,
      lang: widget.lang,
      onCall: _handleCallSeller,
      onChat: _handleChatWithSeller,
    );
  }

  Future<void> _handleCallSeller() async {
    final ad = _updatedAd ?? widget.ad;
    final targetPhone = ad.userPhone ?? '';
    if (targetPhone.trim().isEmpty || targetPhone == '+77000000000') {
      PhoneRequiredBottomSheet.showMissingNotice(
        context,
        targetUserName: ad.userName,
        onChatTap: _handleChatWithSeller,
      );
      return;
    }
    _incrementCallCount();
    final uri = Uri.parse('tel:$targetPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(TranslationService.t('errNoPhoneCallApp', widget.lang)),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(TranslationService.t('errCall', widget.lang).replaceAll('{error}', e.toString())),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _handleChatWithSeller() async {
    if (FirebaseAuth.instance.currentUser == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('auth_chat_prompt', widget.lang),
      );
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (context) => ChatScreen(ad: widget.ad)));
  }

  void _showBargainDialog() {
    ProductBargainSheet.show(
      context: context,
      ad: _updatedAd ?? widget.ad,
      lang: widget.lang,
    );
  }
  Widget _backButton() => Padding(padding: const EdgeInsets.all(8.0), child: _circleButton(Icons.arrow_back_ios_new_rounded, () => Navigator.of(context).maybePop()));
  Widget _shareButton() => CircleAvatar(
    key: _shareButtonKey,
    backgroundColor: Colors.black.withValues(alpha: 0.4),
    radius: 20,
    child: _isSharing
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        : IconButton(
            icon: const Icon(Icons.share_rounded, size: 18, color: Colors.white),
            onPressed: _shareAd,
            padding: EdgeInsets.zero,
          ),
  );
  Widget _circleButton(IconData icon, VoidCallback onTap) => CircleAvatar(backgroundColor: Colors.black.withValues(alpha: 0.4), radius: 20, child: IconButton(icon: Icon(icon, size: 18, color: Colors.white), onPressed: onTap, padding: EdgeInsets.zero));
  Widget _favoriteButton() => Consumer<AppConfigProvider>(builder: (context, config, _) => CircleAvatar(backgroundColor: Colors.black.withValues(alpha: 0.4), radius: 20, child: IconButton(icon: Icon(config.isFavorite(widget.ad.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 20, color: config.isFavorite(widget.ad.id) ? const Color(0xFFEF4444) : Colors.white), onPressed: () async {
    if (FirebaseAuth.instance.currentUser == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('auth_favorites_prompt', widget.lang),
      );
    } else {
      config.toggleFavorite(widget.ad.id);
    }
  }, padding: EdgeInsets.zero)));

  String _formatFullDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }

  void _confirmDeleteReview(ReviewModel review) {
    ProductAdminModerationSheet.showDeleteReview(
      context: context,
      review: review,
      lang: widget.lang,
    );
  }

  void _handleDeleteAd() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(TranslationService.t('delete_ad_title', widget.lang)),
        content: Text(TranslationService.t('delete_ad_desc', widget.lang)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(TranslationService.t('cancel', widget.lang).toUpperCase())),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(TranslationService.t('delete_btn', widget.lang).toUpperCase(), style: const TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance.collection('ads').doc(widget.ad.id).delete();
      if (mounted) Navigator.pop(context);
    }
  }
}



