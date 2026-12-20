import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/screens/my_ads_screen.dart';
import 'package:iqmarket/screens/profile_settings_screen.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/screens/login_screen.dart';
import 'package:iqmarket/screens/home/home_screen.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:iqmarket/screens/about_screen.dart';
import 'package:iqmarket/translations/profile_strings.dart';
import 'package:iqmarket/services/auth_service.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:iqmarket/widgets/secure_image_viewer.dart';
import 'package:iqmarket/widgets/profile/profile_reviews_sheet.dart';
import 'package:iqmarket/widgets/profile/profile_security_sheet.dart';
import 'package:iqmarket/widgets/profile/profile_verification_sheet.dart';
import 'package:iqmarket/widgets/profile/profile_menu_section.dart';

class ProfileScreen extends StatefulWidget {
  final List<AdModel> allAds;
  final List<AdModel> favoriteAds;
  final Function(int) onDeleteAd;
  final Function(int) onApproveAd;
  final Function(int, AdModel) onUpdateAd;
  final Function(String, File?, bool, String, String) onUpdateProfile;
  final String currentName;
  final File? currentImage;
  final bool isBioEnabled;
  final String accType;
  final String lang;
  final Function(String) onToggleFavorite;
  final Function(AdModel) onShowProductDetails;
  final bool isGuest;
  final VoidCallback? onLogout;
  final String currentTheme;
  final Map<String, Map<String, dynamic>> themes;
  final Function(String) onThemeChanged;
  final bool isVerified;

  const ProfileScreen({
    super.key,
    required this.allAds,
    required this.favoriteAds,
    required this.onDeleteAd,
    required this.onApproveAd,
    required this.onUpdateAd,
    required this.onUpdateProfile,
    required this.currentName,
    this.currentImage,
    required this.isBioEnabled,
    required this.accType,
    required this.lang,
    required this.onToggleFavorite,
    required this.onShowProductDetails,
    this.isGuest = false,
    this.onLogout,
    required this.currentTheme,
    required this.themes,
    required this.onThemeChanged,
    this.isVerified = false,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  File? _localImage;
  late String _localName;
  late bool _localBio;
  late String _localAccType;
  late String _localLang;
  late bool _isGuest;
  late String _currentTheme;
  String _firestorePhotoUrl = '';
  // ✅ Кэш стрима: создается один раз в initState, а не новый watcher при каждом setState()
  late Stream<UserModel?> _userStream;

  // Pull-to-refresh: _userStream уже сам обновляется в реальном времени
  // (Firestore .snapshots()), но жест "потянуть вниз" должен быть видимым и
  // явно перепроверять Auth-профиль (email/verified статус меняются не в
  // Firestore, а на стороне FirebaseAuth) — иначе "потянуть вниз" крутится
  // вхолостую и не похож на топовые приложения.
  Future<void> _onRefresh() async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();
    } catch (e) {
      debugPrint('Error reloading auth user: $e');
    }
    if (mounted) setState(() {});
  }

  bool get _isDark => _currentTheme == 'Dark';
  Color get _bgColor => widget.themes[_currentTheme]?['background'] ?? (_isDark ? const Color(0xFF0F172A) : const Color(0xFFF4F7FC));
  Color get _surfaceColor => widget.themes[_currentTheme]?['surface'] ?? (_isDark ? const Color(0xFF1E293B) : Colors.white);
  Color get _txtColor => widget.themes[_currentTheme]?['text'] ?? (_isDark ? Colors.white : const Color(0xFF172033));
  Color get _subtxtColor => widget.themes[_currentTheme]?['subtext'] ?? (_isDark ? Colors.white60 : const Color(0xFF667085));
  Color get _primaryColor => widget.themes[_currentTheme]?['primary'] ?? const Color(0xFF2864E8);

  static const _supportedLangs = {'Русский', 'Қазақша', 'Уйғурчә'};
  String _normalizeLang(String lang) => _supportedLangs.contains(lang) ? lang : 'Русский';

  @override
  void initState() {
    super.initState();
    _localImage = widget.currentImage;
    _localName = widget.currentName;
    _localBio = widget.isBioEnabled;
    _localAccType = widget.accType;
    _localLang = _normalizeLang(widget.lang);
    _isGuest = widget.isGuest;
    _currentTheme = widget.currentTheme;
    _isVerified = widget.isVerified;
    _firestorePhotoUrl = '';
    // ✅ Инициализируем стрим один раз — Firestore watcher живёт весь жизненный цикл экрана
    _userStream = UserService.getUserStream();
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lang != oldWidget.lang) {
      _localLang = _normalizeLang(widget.lang);
    }
  }

  late bool _isVerified;

  String _t(String key) {
    final entry = profileStrings[key];
    if (entry == null) return key;
    return entry[_localLang] ?? entry['Русский'] ?? key;
  }

  @override
  Widget build(BuildContext context) {
    try {
      final providerLang = Provider.of<AppConfigProvider>(context).language;
      _localLang = _normalizeLang(providerLang);
    } catch (_) {}

    return Scaffold(
      backgroundColor: _bgColor,
      body: StreamBuilder<UserModel?>(
        stream: _userStream, // ✅ Кэшированный стрим: без дублирования Reads
        builder: (context, snapshot) {
          final user = snapshot.data;
          if (user != null) {
            _localName = user.name;
            _isVerified = user.isVerified;
            _localAccType = user.accountType;
            _firestorePhotoUrl = user.photoUrl;
            _isGuest = false; // Auto-recover from Guest if a user document is loaded
          }

          final String currentUid = user?.uid ?? UserService.currentUid ?? '';
          final String displayName = _isGuest ? _t('guest') : (user?.name ?? _localName);
          final String photoUrl = user?.photoUrl ?? '';

          return RefreshIndicator(
            onRefresh: _onRefresh,
            color: const Color(0xFF2864E8),
            child: CustomScrollView(
            // AlwaysScrollableScrollPhysics вложен, чтобы жест
            // "потянуть вниз" срабатывал даже если контент короче экрана.
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              SliverAppBar(
                expandedHeight: 200,
                pinned: true,
                elevation: 0,
                backgroundColor: const Color(0xFF2864E8),
                leading: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Center(
                    child: Container(
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ),
                ),
                actions: const [],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF2864E8), Color(0xFF1E52C7)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                      ),
                      Positioned(
                        top: -50, right: -50,
                        child: Container(width: 200, height: 200, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), shape: BoxShape.circle)),
                      ),
                      Positioned(
                        bottom: 20,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 4),
                                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 20, offset: const Offset(0, 10))],
                                  ),
                                  child: GestureDetector(
                                    onTap: () => _showFullScreenPhoto(photoUrl),
                                    child: Hero(
                                      tag: 'avatar_full',
                                      child: CircleAvatar(
                                        radius: 54,
                                        backgroundColor: const Color(0xFFF1F5F9),
                                        backgroundImage: (photoUrl.isNotEmpty && photoUrl.startsWith('http'))
                                          ? NetworkImage(photoUrl) as ImageProvider
                                          : (_localImage != null ? FileImage(_localImage!) : null),

                                        child: (photoUrl.isEmpty && _localImage == null)
                                          ? const Icon(Icons.person_rounded, size: 56, color: Color(0xFF2864E8))
                                          : null,
                                      ),
                                    ),
                                  ),
                                ),
                                if (!_isGuest && _isVerified)
                                  Positioned(
                                    bottom: 2,
                                    right: 2,
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2864E8),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2.5),
                                      ),
                                      child: const Icon(Icons.check_rounded, color: Colors.white, size: 13),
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
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    const SizedBox(height: 15),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              displayName,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w700, color: _txtColor, letterSpacing: -0.3),
                            ),
                          ),
                          if (!_isGuest && _isVerified) ...[
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(_t('verified_info')),
                                    backgroundColor: const Color(0xFF229ED9),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                );
                              },
                              child: const Icon(Icons.verified_rounded, color: Color(0xFF2864E8), size: 20),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (!_isGuest && currentUid.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: currentUid));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(_t('idCopiedMsg').replaceAll('{uid}', currentUid)),
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 2),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: _isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'ID: ${currentUid.length > 8 ? currentUid.substring(0, 8) : currentUid}',
                                    style: GoogleFonts.firaCode(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF2864E8),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(Icons.copy_rounded, size: 14, color: Color(0xFF2864E8)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 25),
                    if (!_isGuest) ...[
                      _buildStatsBar(user),
                      const SizedBox(height: 25),
                    ],
                    if (_isGuest) ...[
                      _buildGuestBanner(),
                      const SizedBox(height: 25),
                    ],
                    if (!_isGuest) ...[
                      _buildVerificationSection(),
                      const SizedBox(height: 25),
                    ],
                    _buildSimplifiedMenu(),
                    const SizedBox(height: 35),
                    if (!_isGuest) _buildLogoutButton(context),
                    const SizedBox(height: 35),
                  ],
                ),
              ),
            ],
            ),
          );
        }
      ),
    );
  }



  Widget _buildStatsBar(UserModel? user) {
    // user == null значит первый кадр стрима ещё не дошёл (или сеть
    // медленная) — до этого момента честно показываем скелетон вместо
    // рейтинга 5.0/0 отзывов: иначе на секунду мелькают чужие цифры,
    // которые тут же меняются на настоящие.
    final bool isLoadingStats = user == null;
    final int reviewsCount = user?.reviewsCount ?? 0;
    // Стартовый рейтинг 5.0 у всех пользователей, пока не набрано минимум 5 отзывов
    final bool isNewcomer = reviewsCount < 5;
    final double rawRating = isNewcomer ? 5.0 : (user?.rating ?? 5.0);
    final String rating = rawRating.toStringAsFixed(1);
    final String reviews = reviewsCount.toString();

    String ratingDesc = _t('rating_stat').toUpperCase();
    if (isNewcomer) {
      if (_localLang == 'Қазақша') {
        ratingDesc = reviewsCount > 0 ? 'Бастапқы рейтинг ($reviewsCount/5)' : 'Бастапқы рейтинг';
      } else if (_localLang == 'Уйғурчә') {
        ratingDesc = reviewsCount > 0 ? 'Дәсләпки рейтинг ($reviewsCount/5)' : 'Дәсләпки рейтинг';
      } else {
        ratingDesc = reviewsCount > 0 ? 'Стартовый рейтинг ($reviewsCount/5)' : 'Стартовый рейтинг';
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: () {
          if (user != null) {
            _showMyReviewsBottomSheet(user.uid);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 24),
          decoration: BoxDecoration(
            color: _surfaceColor,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 24, offset: const Offset(0, 12))],
            border: Border.all(color: _isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 24),
                        const SizedBox(width: 8),
                        Flexible(
                          child: isLoadingStats
                              ? _ShimmerBox(width: 30, height: 22, color: _subtxtColor.withValues(alpha: 0.15))
                              : Text(
                                  rating,
                                  style: GoogleFonts.inter(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    color: _txtColor
                                  ),
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ratingDesc,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _subtxtColor,
                        letterSpacing: 1.0
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                width: 1, 
                height: 40, 
                color: _subtxtColor.withValues(alpha: 0.1),
                margin: const EdgeInsets.symmetric(horizontal: 12),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    isLoadingStats
                        ? _ShimmerBox(width: 20, height: 22, color: _subtxtColor.withValues(alpha: 0.15))
                        : Text(
                            reviews,
                            style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: _txtColor),
                            textAlign: TextAlign.center,
                          ),
                    const SizedBox(height: 4),
                    Text(
                      _t('reviews_stat').toUpperCase(), 
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: _subtxtColor, letterSpacing: 1.0),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMyReviewsBottomSheet(String userId) {
    ProfileReviewsSheet.show(
      context: context,
      userId: userId,
      lang: _localLang,
      isDark: _isDark,
    );
  }

  Widget _buildVerificationSection() {
    if (_isGuest || _isVerified) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0088CC), Color(0xFF229ED9)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0088CC).withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _showVerificationBottomSheet(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.telegram,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t('verify_cta_banner'),
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _t('verification_desc'),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 14),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showVerificationBottomSheet() {
    ProfileVerificationSheet.show(
      context: context,
      lang: _localLang,
      isDark: _isDark,
      onVerified: (phone) async {
        setState(() => _isVerified = true);
        StorageService.saveProfile(
          _localName,
          _firestorePhotoUrl,
          _localBio,
          _localAccType,
          isVerified: true,
        );
        await StorageService.setString('user_phone', phone);
      },
    );
  }



  Widget _buildSimplifiedMenu() {
    return ProfileMenuSection(
      isGuest: _isGuest,
      isDark: _isDark,
      lang: _localLang,
      accType: _localAccType,
      themes: widget.themes,
      currentTheme: _currentTheme,
      primaryColor: _primaryColor,
      surfaceColor: _surfaceColor,
      txtColor: _txtColor,
      subtxtColor: _subtxtColor,
      onOpenSettings: () => _openSettings(_firestorePhotoUrl),
      onOpenMyAds: _openMyAds,
      onOpenSecurityDialog: _showSecurityDialog,
      onOpenStore: _openStore,
      onShowAboutDialog: _showAboutDialog,
      onShowProductDetails: widget.onShowProductDetails,
    );
  }



  void _openMyAds() {
    Navigator.push(context, MaterialPageRoute(builder: (context) => MyAdsScreen(
      lang: _localLang,
    )));
  }








  void _showFullScreenPhoto(String photoUrl) {
    if (photoUrl.isNotEmpty && photoUrl.startsWith('http')) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SecureImageViewerScreen(
            imageUrl: photoUrl,
            heroTag: 'avatar_full',
          ),
        ),
      );
    } else if (_localImage != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SecureImageViewerScreen(
            file: _localImage,
            heroTag: 'avatar_full',
          ),
        ),
      );
    }
  }

  void _openSettings(String currentPhotoUrl) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => ProfileSettingsScreen(
      currentName: _localName,
      profileImagePath: currentPhotoUrl.isNotEmpty ? currentPhotoUrl : _localImage?.path,
      isBioEnabled: _localBio,
      accType: _localAccType,
      lang: _localLang,
      currentTheme: _currentTheme,
      themes: widget.themes,
      onThemeChanged: (theme) {
        setState(() => _currentTheme = theme);
        widget.onThemeChanged(theme);
      },
      onSave: (newName, newImg, newBio, newType, newLang) {
        setState(() {
          _localName = newName;
          if (newImg != null) _localImage = newImg;
          _localBio = newBio;
          _localAccType = newType;
          _localLang = _normalizeLang(newLang);
          widget.onUpdateProfile(newName, newImg, newBio, newType, newLang);
        });
      },
    )));
  }



  void _showSecurityDialog() {
    ProfileSecuritySheet.show(
      context: context,
      lang: _localLang,
      isDark: _isDark,
    );
  }

  void _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('logout_title')),
        content: Text(_t('logout_content')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(_t('confirm_logout'), style: const TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      await AuthService.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const IQMarketHome()),
          (route) => false,
        );
      }
    }
  }

  void _showLocalError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.redAccent));
  }
  Widget _buildGuestBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _primaryColor.withValues(alpha: 0.1)),
        boxShadow: [BoxShadow(color: _primaryColor.withValues(alpha: 0.05), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        children: [
          Icon(Icons.person_add_rounded, size: 48, color: _primaryColor),
          const SizedBox(height: 16),
          Text(
            _t('guest_join_title'),
            style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: _txtColor),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _t('guest_join_desc'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w400, color: _subtxtColor, height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                final currentLang = Provider.of<AppConfigProvider>(context, listen: false).language;
                await Navigator.push(context, MaterialPageRoute(builder: (_) => LoginScreen(lang: currentLang, returnToCallerOnSuccess: true)));
                // Стрим был закэширован на момент, когда юзер ещё был гостем (см. initState) —
                // без этого пересоздания экран навсегда остался бы в гостевом виде после входа.
                if (mounted) setState(() => _userStream = UserService.getUserStream());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: Text(_t('guest_login_btn'), style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => _handleLogout(),
          icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
          label: Text(_t('logout'), style: GoogleFonts.inter(color: Colors.redAccent, fontWeight: FontWeight.w600, fontSize: 15)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 18),
            side: const BorderSide(color: Colors.redAccent),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ),
    );
  }



  void _openStore() async {
    final appId = "com.iqmarket.app";
    final url = Platform.isAndroid 
        ? Uri.parse("https://play.google.com/store/apps/details?id=$appId")
        : Uri.parse("https://apps.apple.com/app/id64748B"); // Replace with real iOS ID when available
    
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      _showLocalError(_t('failed_open_store'));
    }
  }

  void _showAboutDialog() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AboutScreen(lang: _localLang),
      ),
    );
  }
}

/// Лёгкая пульсирующая заглушка для чисел (рейтинг/отзывы), пока не пришёл
/// первый ответ стрима — вместо того чтобы на миг показать чужие значения.
class _ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final Color color;

  const _ShimmerBox({required this.width, required this.height, required this.color});

  @override
  State<_ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<_ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 0.9).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(6)),
      ),
    );
  }
}
