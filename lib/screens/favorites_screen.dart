import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/services/network_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/widgets/product_card.dart';

class FavoritesScreen extends StatefulWidget {
  final String lang;
  final Map<String, Map<String, dynamic>> themes;
  final String currentTheme;
  final Function(AdModel) onShowDetails;
  final Future<List<AdModel>> Function(List<String> ids)? adsLoader;

  const FavoritesScreen({
    super.key,
    required this.lang,
    required this.themes,
    required this.currentTheme,
    required this.onShowDetails,
    this.adsLoader,
  });

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  Color get _bgColor =>
      widget.themes[widget.currentTheme]?['background'] ?? Theme.of(context).scaffoldBackgroundColor;
  Color get _surfaceColor =>
      widget.themes[widget.currentTheme]?['surface'] ?? Theme.of(context).colorScheme.surface;
  Color get _txtColor =>
      widget.themes[widget.currentTheme]?['text'] ?? Theme.of(context).colorScheme.onSurface;
  Color get _subtxtColor =>
      widget.themes[widget.currentTheme]?['subtext'] ??
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);

  int _activeTab = 0; // 0 = Объявления, 1 = Справочник
  List<String> _currentIds = [];
  List<AdModel>? _loadedAds;
  bool _isLoading = false;
  bool _hasError = false;
  int _loadToken = 0;

  List<String> _currentDirIds = [];
  List<DirectoryItemModel>? _loadedDirItems;
  bool _isDirLoading = false;
  int _dirLoadToken = 0;

  bool _areListsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  String _t(String key) {
    final translations = {
      'title': {'Русский': 'Избранное', 'Қазақша': 'Таңдаулы', 'Уйғурчә': 'Талланған'},
      'empty_title': {
        'Русский': 'Пока ничего нет',
        'Қазақша': 'Әлі ештеңе жоқ',
        'Уйғурчә': 'Һеч нәрсә йоқ',
      },
      'empty_subtitle': {
        'Русский': 'Добавляйте товары в избранное, чтобы не потерять их',
        'Қазақша': 'Тауарларды жоғалтып алмау үшін таңдаулыларға қосыңыз',
        'Уйғурчә': 'Таварларни йоқитип қоймаслиқ үчүн талланғанларға қошуң',
      },
      'error_title': {
        'Русский': 'Не удалось загрузить избранное',
        'Қазақша': 'Таңдаулыларды жүктеу мүмкін болмады',
        'Уйғурчә': 'Талланғанларни жүкләш мүмкин болмиди',
      },
      'retry': {
        'Русский': 'Повторить',
        'Қазақша': 'Қайталау',
        'Уйғурчә': 'Қайта синаш',
      },
    };
    return translations[key]?[widget.lang] ?? translations[key]?['Русский'] ?? key;
  }

  Future<void> _fetchFavorites(int token, List<String> requestedIds) async {
    try {
      final loader =
          widget.adsLoader ?? ((ids) => AdService.getAdsByIds(ids, throwOnError: true));
      final ads = await loader(requestedIds);
      if (!mounted || token != _loadToken) return;

      setState(() {
        _loadedAds = ads;
        _isLoading = false;
        _hasError = false;
      });

      // Чистим только реально удалённые из базы объявления и только при активном онлайне
      if (ads.length < requestedIds.length) {
        final bool isOffline =
            widget.adsLoader != null ? false : await NetworkService.isOffline();
        if (!mounted || token != _loadToken || isOffline) return;

        final existingIds = ads.map((e) => e.id).toSet();
        final deadIds = requestedIds.where((id) => !existingIds.contains(id)).toList();
        if (deadIds.isNotEmpty) {
          await context.read<AppConfigProvider>().removeFavorites(deadIds);
        }
      }
    } catch (e) {
      debugPrint('[FavoritesScreen] Error loading favorites: $e');
      if (!mounted || token != _loadToken) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  Future<void> _fetchDirectoryFavorites(
      int token, List<String> requestedIds) async {
    try {
      final items = await DirectoryService.getItemsByIds(requestedIds);
      if (!mounted || token != _dirLoadToken) return;
      setState(() {
        _loadedDirItems = items;
        _isDirLoading = false;
      });
    } catch (e) {
      debugPrint('[FavoritesScreen] Error loading directory favorites: $e');
      if (!mounted || token != _dirLoadToken) return;
      setState(() {
        _isDirLoading = false;
      });
    }
  }

  void _reload() {
    if (_currentIds.isEmpty) return;
    final token = ++_loadToken;
    final requestedIds = List<String>.from(_currentIds);
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    _fetchFavorites(token, requestedIds);
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<AppConfigProvider>();
    final favoriteIds = config.favoriteIds.toList();
    final favoriteDirIds = config.favoriteDirectoryIds.toList();

    if (!_areListsEqual(_currentIds, favoriteIds)) {
      _currentIds = List<String>.from(favoriteIds);
      final token = ++_loadToken;
      if (favoriteIds.isEmpty) {
        _loadedAds = const [];
        _isLoading = false;
        _hasError = false;
      } else {
        final requestedIds = List<String>.from(favoriteIds);
        _isLoading = true;
        _hasError = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && token == _loadToken) {
            _fetchFavorites(token, requestedIds);
          }
        });
      }
    }

    if (!_areListsEqual(_currentDirIds, favoriteDirIds)) {
      _currentDirIds = List<String>.from(favoriteDirIds);
      final dirToken = ++_dirLoadToken;
      if (favoriteDirIds.isEmpty) {
        _loadedDirItems = const [];
        _isDirLoading = false;
      } else {
        final requestedDirIds = List<String>.from(favoriteDirIds);
        _isDirLoading = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && dirToken == _dirLoadToken) {
            _fetchDirectoryFavorites(dirToken, requestedDirIds);
          }
        });
      }
    }

    final currentSet = _currentIds.toSet();
    final visibleAds =
        (_loadedAds ?? const <AdModel>[]).where((ad) => currentSet.contains(ad.id)).toList();

    final currentDirSet = _currentDirIds.toSet();
    final visibleDirItems = (_loadedDirItems ?? const <DirectoryItemModel>[])
        .where((item) => currentDirSet.contains(item.id))
        .toList();

    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _surfaceColor,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: Icon(Icons.arrow_back_ios_new, color: _txtColor, size: 20),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: Text(
          _t('title'),
          style: GoogleFonts.inter(color: _txtColor, fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: _surfaceColor,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: _favSegmentBtn(
                    label:
                        '${TranslationService.t('dir_fav_tab_ads', widget.lang)}${favoriteIds.isNotEmpty ? ' (${favoriteIds.length})' : ''}',
                    selected: _activeTab == 0,
                    onTap: () => setState(() => _activeTab = 0),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _favSegmentBtn(
                    label:
                        '${TranslationService.t('dir_fav_tab_directory', widget.lang)}${favoriteDirIds.isNotEmpty ? ' (${favoriteDirIds.length})' : ''}',
                    selected: _activeTab == 1,
                    onTap: () => setState(() => _activeTab = 1),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _activeTab == 0
                ? (favoriteIds.isEmpty
                    ? _buildEmptyState()
                    : _buildBody(visibleAds))
                : (favoriteDirIds.isEmpty
                    ? _buildDirectoryEmptyState()
                    : _buildDirectoryBody(visibleDirItems)),
          ),
        ],
      ),
    );
  }

  Widget _favSegmentBtn({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF2563EB) : _bgColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : _txtColor,
          ),
        ),
      ),
    );
  }

  Widget _buildDirectoryBody(List<DirectoryItemModel> items) {
    if (_isDirLoading && items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (items.isEmpty) {
      return _buildDirectoryEmptyState();
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = items[index];
        final phone = item.phone.isNotEmpty ? item.phone : item.whatsapp;
        return Container(
          decoration: BoxDecoration(
            color: _surfaceColor,
            borderRadius: BorderRadius.circular(18),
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
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DirectoryDetailScreen(item: item),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    item.photos.isNotEmpty
                        ? GestureDetector(
                            onTap: () {
                              AppHaptics.light();
                              DirectoryPhotoViewer.openUrls(
                                context,
                                item.photos,
                                initialIndex: 0,
                                title: item.title,
                              );
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CachedNetworkImage(
                                imageUrl: item.photos.first,
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) =>
                                    _dirThumbFallback(item),
                              ),
                            ),
                          )
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: _dirThumbFallback(item),
                          ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _txtColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${TranslationService.translateDirectorySubCategory(item.subCategory, widget.lang)} • ${item.city}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: _subtxtColor,
                            ),
                          ),
                          if (item.reviewsCount > 0) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(Icons.star_rounded,
                                    size: 15, color: Color(0xFFF59E0B)),
                                const SizedBox(width: 3),
                                Text(
                                  '${item.ratingAvg.toStringAsFixed(1)} (${item.reviewsCount})',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _txtColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (phone.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.call_rounded,
                            color: Color(0xFF2563EB)),
                        onPressed: () =>
                            DirectoryActionHelpers.callPhone(context, phone),
                      ),
                    IconButton(
                      icon: const Icon(Icons.favorite_rounded,
                          color: Color(0xFFEF4444)),
                      onPressed: () => context
                          .read<AppConfigProvider>()
                          .toggleDirectoryFavorite(item.id),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _dirThumbFallback(DirectoryItemModel item) {
    return Container(
      width: 56,
      height: 56,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: item.section.gradientColors),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Image.asset(
        item.section.assetPath,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          item.section.fallbackIcon,
          color: item.section.accentColor,
        ),
      ),
    );
  }

  Widget _buildDirectoryEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.storefront_outlined,
              size: 76, color: _subtxtColor.withValues(alpha: 0.25)),
          const SizedBox(height: 18),
          Text(
            _t('empty_title'),
            style: GoogleFonts.inter(
                fontSize: 20, fontWeight: FontWeight.w900, color: _txtColor),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 38),
            child: Text(
              TranslationService.t('dir_fav_empty_sub', widget.lang),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: _subtxtColor,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(List<AdModel> visibleAds) {
    if (_isLoading && visibleAds.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_hasError && visibleAds.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cloud_off_rounded, size: 64, color: _subtxtColor.withValues(alpha: 0.4)),
              const SizedBox(height: 16),
              Text(
                _t('error_title'),
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _txtColor,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _reload,
                child: Text(_t('retry')),
              ),
            ],
          ),
        ),
      );
    }

    if (visibleAds.isEmpty) {
      return _buildEmptyState();
    }

    final screenWidth = MediaQuery.of(context).size.width;
    const double gridPadding = 16 * 2;
    const double crossAxisSpacing = 12;
    const double infoBlockHeight = 84;
    final cellWidth = (screenWidth - gridPadding - crossAxisSpacing) / 2;
    final mainAxisExtent = cellWidth * 5 / 4 + infoBlockHeight;

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: crossAxisSpacing,
        mainAxisSpacing: 12,
        mainAxisExtent: mainAxisExtent,
      ),
      itemCount: visibleAds.length,
      itemBuilder: (context, index) {
        final ad = visibleAds[index];
        return ProductCard(
          heroPrefix: 'fav_',
          ad: ad,
          onTap: () => widget.onShowDetails(ad),
          onToggleFavorite: () {
            context.read<AppConfigProvider>().toggleFavorite(ad.id);
          },
          isFavorite: true,
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.favorite_border_rounded, size: 80, color: _subtxtColor.withValues(alpha: 0.2)),
          const SizedBox(height: 20),
          Text(
            _t('empty_title'),
            style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w900, color: _txtColor),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              _t('empty_subtitle'),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: _subtxtColor,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
