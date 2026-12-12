import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/services/network_service.dart';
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

  List<String> _currentIds = [];
  List<AdModel>? _loadedAds;
  bool _isLoading = false;
  bool _hasError = false;
  int _loadToken = 0;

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
    final favoriteIds = context.watch<AppConfigProvider>().favoriteIds.toList();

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

    final currentSet = _currentIds.toSet();
    final visibleAds =
        (_loadedAds ?? const <AdModel>[]).where((ad) => currentSet.contains(ad.id)).toList();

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
      body: favoriteIds.isEmpty
          ? _buildEmptyState()
          : _buildBody(visibleAds),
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
