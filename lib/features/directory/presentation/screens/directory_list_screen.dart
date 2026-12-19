import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/my_directory_submissions_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/utils/fuzzy_matcher.dart';
import 'package:iqmarket/utils/search_normalizer.dart';
import 'package:iqmarket/widgets/auth_gate_bottom_sheet.dart';
import 'package:iqmarket/widgets/home/voice_search_bottom_sheet.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class DirectoryListScreen extends StatefulWidget {
  final DirectorySection section;
  final String initialCity;
  final List<DirectoryItemModel>? initialItems;

  const DirectoryListScreen({
    super.key,
    required this.section,
    this.initialCity = 'Все',
    this.initialItems,
  });

  @override
  State<DirectoryListScreen> createState() => _DirectoryListScreenState();
}

class _DirectoryListScreenState extends State<DirectoryListScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final stt.SpeechToText _speech = stt.SpeechToText();
  String _selectedSubCategory = 'Все';
  String _searchQuery = '';
  bool _onlyFavorites = false;
  bool _isLoading = true;
  String? _error;
  List<DirectoryItemModel> _items = [];
  List<DirectoryItemModel> _quickEmergencyStrip = [];

  @override
  void initState() {
    super.initState();
    SearchNormalizer.ensureLoaded().then((_) {
      if (mounted && _searchQuery.trim().isNotEmpty) {
        setState(() {});
      }
    });
    if (widget.initialItems != null) {
      _items = widget.initialItems!;
      _isLoading = false;
      if (widget.section == DirectorySection.masters) {
        _quickEmergencyStrip = DirectoryDefaultData.baseEmergencyItems.take(3).toList();
      }
    } else {
      _loadData();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    setState(() {
      if (_items.isEmpty) _isLoading = true;
      _error = null;
    });

    try {
      final list = await DirectoryService.getApprovedItems(
        section: widget.section,
        city: widget.initialCity,
        forceRefresh: forceRefresh,
      );

      List<DirectoryItemModel> strip = [];
      if (widget.section == DirectorySection.masters) {
        final emergency = await DirectoryService.getApprovedItems(
          section: DirectorySection.emergency,
          city: widget.initialCity,
        );
        strip = emergency.take(3).toList();
      }

      if (!mounted) return;
      setState(() {
        _items = list;
        _quickEmergencyStrip = strip;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _listen(String lang) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VoiceSearchBottomSheet(
        speech: _speech,
        lang: lang,
      ),
    );
    if (result != null && result.trim().isNotEmpty && mounted) {
      setState(() {
        _searchController.text = result.trim();
        _searchQuery = result.trim();
      });
    }
  }

  List<DirectoryItemModel> _filteredItems(
      String lang, Set<String> favoriteDirIds) {
    final q = _searchQuery.trim();
    final filtered = _items.where((item) {
      if (_onlyFavorites && !favoriteDirIds.contains(item.id)) {
        return false;
      }
      if (_selectedSubCategory != 'Все') {
        if (_selectedSubCategory == 'Аптека 24/7') {
          final is24 = item.is24Hours || item.subCategory == 'Аптека 24/7';
          if (!is24) return false;
        } else if (_selectedSubCategory == 'Донер и фастфуд') {
          final matches = item.subCategory == 'Донер и фастфуд' ||
              item.subCategory == 'Фастфуд' ||
              item.tags.contains('Донер и фастфуд') ||
              item.tags.contains('Фастфуд');
          if (!matches) return false;
        } else if (_selectedSubCategory == 'Торты и выпечка') {
          final matches = item.subCategory == 'Торты и выпечка' ||
              item.subCategory == 'Выпечка' ||
              item.tags.contains('Торты и выпечка') ||
              item.tags.contains('Выпечка');
          if (!matches) return false;
        } else if (_selectedSubCategory == 'Массаж / Массажист') {
          final matches = item.subCategory == 'Массаж / Массажист' ||
              item.subCategory == 'Массаж' ||
              item.tags.contains('Массаж / Массажист') ||
              item.tags.contains('Массаж');
          if (!matches) return false;
        } else if (_selectedSubCategory == 'Грузоперевозки / Спецтехника') {
          final matches =
              item.subCategory == 'Грузоперевозки / Спецтехника' ||
                  item.subCategory == 'Грузоперевозки' ||
                  item.tags.contains('Грузоперевозки / Спецтехника') ||
                  item.tags.contains('Грузоперевозки');
          if (!matches) return false;
        } else if (item.subCategory != _selectedSubCategory &&
            !item.tags.contains(_selectedSubCategory)) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final menuText = item.menuItems
            .map((m) => '${m.name} ${m.category} ${m.description}')
            .join(' ');
        final localizedSub =
            TranslationService.translateDirectorySubCategory(item.subCategory, lang);
        final deliveryLabel = item.deliveryType != 'none'
            ? TranslationService.translateDeliveryLabel(item.deliveryType, lang)
            : '';
        final localizedTags = item.tags
            .map((t) => TranslationService.translateDirectorySubCategory(t, lang))
            .join(' ');
        final localizedPayments = item.paymentMethods
            .map((p) => TranslationService.translateDirectorySubCategory(p, lang))
            .join(' ');
        final hay =
            '${item.title} ${item.subCategory} $localizedSub $deliveryLabel ${item.tags.join(' ')} $localizedTags ${item.paymentMethods.join(' ')} $localizedPayments ${item.description} ${item.address} ${item.city} $menuText';
        if (!FuzzyMatcher.isMatch(q, hay)) return false;
      }
      return true;
    }).toList();

    if (q.isNotEmpty && filtered.length > 1) {
      filtered.sort((a, b) {
        final menuA = a.menuItems
            .map((m) => '${m.name} ${m.category} ${m.description}')
            .join(' ');
        final menuB = b.menuItems
            .map((m) => '${m.name} ${m.category} ${m.description}')
            .join(' ');
        final scoreA = FuzzyMatcher.scoreMatch(
          query: q,
          title: a.title,
          description: a.description,
          category: a.subCategory,
          location: '${a.city} ${a.address}',
          extraText: '${a.tags.join(' ')} $menuA',
        );
        final scoreB = FuzzyMatcher.scoreMatch(
          query: q,
          title: b.title,
          description: b.description,
          category: b.subCategory,
          location: '${b.city} ${b.address}',
          extraText: '${b.tags.join(' ')} $menuB',
        );
        return scoreB.compareTo(scoreA);
      });
    }

    return filtered;
  }

  Future<void> _openSubmit(String lang) async {
    if (UserService.currentUid == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('dir_auth_required', lang),
      );
      return;
    }
    final bool isAdmin = StorageService.getString('account_type') == 'admin';
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DirectorySubmitScreen(
          initialSection: widget.section,
          initialCity: widget.initialCity,
          isAdminMode: isAdmin,
        ),
      ),
    );
    if (created == true && mounted) {
      _loadData(forceRefresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<AppConfigProvider>();
    final lang = config.language;
    final subCats = widget.section.subCategories;
    final visibleItems = _filteredItems(lang, config.favoriteDirectoryIds);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.section.flatTitle(lang),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        actions: [
          IconButton(
            tooltip: TranslationService.t('dir_fav_only_tooltip', lang),
            visualDensity: VisualDensity.compact,
            icon: Icon(
              _onlyFavorites
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: _onlyFavorites
                  ? const Color(0xFFEF4444)
                  : const Color(0xFF475569),
            ),
            onPressed: () => setState(() => _onlyFavorites = !_onlyFavorites),
          ),
          if (UserService.currentUid != null)
            IconButton(
              tooltip: TranslationService.t('dir_my_submissions', lang),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.assignment_outlined,
                  color: Color(0xFF475569)),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MyDirectorySubmissionsScreen(),
                  ),
                );
              },
            ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Center(
              child: Material(
                color: const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _openSubmit(lang),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add_rounded,
                            size: 16, color: Colors.white),
                        const SizedBox(width: 3),
                        Text(
                          TranslationService.t('dir_add_btn', lang),
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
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
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: TranslationService.t('dir_search_hint', lang),
                    hintStyle: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFF94A3B8),
                    ),
                    prefixIcon: const Icon(Icons.search_rounded,
                        color: Color(0xFF64748B)),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_searchQuery.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                        IconButton(
                          icon: const Icon(
                            Icons.mic_none_rounded,
                            color: Color(0xFF2563EB),
                            size: 21,
                          ),
                          onPressed: () => _listen(lang),
                        ),
                      ],
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: subCats.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = subCats[index];
                      final selected = cat == _selectedSubCategory;
                      final is24 = cat == 'Аптека 24/7';
                      return GestureDetector(
                        onTap: () =>
                            setState(() => _selectedSubCategory = cat),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 13, vertical: 6),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFF2563EB)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected
                                  ? const Color(0xFF2563EB)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (is24) ...[
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? Colors.white
                                        : const Color(0xFF10B981),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                TranslationService.translateDirectorySubCategory(cat, lang),
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFF334155),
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
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadData(forceRefresh: true),
              child: _buildBody(visibleItems, lang),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(List<DirectoryItemModel> visibleItems, String lang) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && visibleItems.isEmpty) {
      return ListView(
        children: [
          SizedBox(
            height: 360,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_rounded,
                      size: 52, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text(
                    TranslationService.t('dir_load_error', lang),
                    style: GoogleFonts.inter(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  TextButton(
                    onPressed: () => _loadData(forceRefresh: true),
                    child: Text(TranslationService.t('try_again', lang)),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        if (widget.section == DirectorySection.masters &&
            _quickEmergencyStrip.isNotEmpty) ...[
          _buildQuickEmergencyStrip(lang),
          const SizedBox(height: 12),
        ],
        if (visibleItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Image.asset(
                  widget.section.assetPath,
                  height: 78,
                  errorBuilder: (_, __, ___) => Icon(
                    widget.section.fallbackIcon,
                    size: 54,
                    color: widget.section.accentColor,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  TranslationService.t('dir_empty_title', lang),
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  TranslationService.t('dir_empty_sub', lang),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          )
        else
          ...visibleItems.map((item) => _DirectoryItemCard(
                item: item,
                lang: lang,
                searchQuery: _searchQuery.trim(),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DirectoryDetailScreen(
                        item: item,
                        initialMenuSearch: _searchQuery.trim(),
                      ),
                    ),
                  );
                },
              )),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFDBEAFE)),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined,
                  size: 18, color: Color(0xFF10B981)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  TranslationService.t('dir_moderation_notice', lang),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickEmergencyStrip(String lang) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDBEAFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded,
                  size: 18, color: Color(0xFFF59E0B)),
              const SizedBox(width: 4),
              Text(
                TranslationService.t('dir_important_strip_title', lang),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DirectoryListScreen(
                        section: DirectorySection.emergency,
                        initialCity: widget.initialCity,
                      ),
                    ),
                  );
                },
                child: Text(
                  TranslationService.t('dir_all_arrow', lang),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF2563EB),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickEmergencyStrip
                .where((e) => e.phone.isNotEmpty)
                .map(
                  (e) => InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () =>
                        DirectoryActionHelpers.callPhone(context, e.phone),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            e.title,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Icon(Icons.call_rounded,
                              size: 13, color: Color(0xFF2563EB)),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _DirectoryItemCard extends StatelessWidget {
  final DirectoryItemModel item;
  final String lang;
  final String searchQuery;
  final VoidCallback onTap;

  const _DirectoryItemCard({
    required this.item,
    required this.lang,
    this.searchQuery = '',
    required this.onTap,
  });

  List<DirectoryMenuItem> get _matchingDishes {
    if (searchQuery.isEmpty ||
        (item.section != DirectorySection.cafe &&
            item.section != DirectorySection.hotSprings)) {
      return const [];
    }
    return item.menuItems
        .where((m) => FuzzyMatcher.isMatch(
            searchQuery, '${m.name} ${m.category} ${m.description}'))
        .take(2)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final String query2Gis = '${item.city} ${item.address} ${item.title}'.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                              borderRadius: BorderRadius.circular(14),
                              child: Stack(
                                children: [
                                  CachedNetworkImage(
                                    imageUrl: item.photos.first,
                                    width: 58,
                                    height: 58,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => _thumbFallback(),
                                    errorWidget: (_, __, ___) =>
                                        _thumbFallback(),
                                  ),
                                  if (item.photos.length > 1)
                                    Positioned(
                                      right: 3,
                                      bottom: 3,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.65),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${item.photos.length}',
                                          style: GoogleFonts.inter(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          )
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: _thumbFallback(),
                          ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              if (item.is24Hours)
                                Container(
                                  margin: const EdgeInsets.only(left: 6),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '24/7',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 4),
                              Builder(
                                builder: (ctx) {
                                  final cfg = ctx.watch<AppConfigProvider>();
                                  final isFav =
                                      cfg.isDirectoryFavorite(item.id);
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () =>
                                        cfg.toggleDirectoryFavorite(item.id),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        isFav
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        size: 20,
                                        color: isFav
                                            ? const Color(0xFFEF4444)
                                            : const Color(0xFF94A3B8),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          if (item.tags.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: item.tags
                                  .take(3)
                                  .map(
                                    (t) => Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        TranslationService
                                            .translateDirectorySubCategory(
                                                t, lang),
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF2563EB),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ] else if (item.description.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              item.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.star_rounded,
                                      size: 16, color: Color(0xFFF59E0B)),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      item.reviewsCount > 0
                                          ? '${item.ratingAvg.toStringAsFixed(1)} (${item.reviewsCount})'
                                          : TranslationService.t('dir_new_badge', lang),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (item.workingHours.isNotEmpty &&
                                  !item.is24Hours)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.access_time_rounded,
                                        size: 14, color: Color(0xFF64748B)),
                                    const SizedBox(width: 3),
                                    Flexible(
                                      child: Text(
                                        item.workingHours,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              if ((item.section == DirectorySection.cafe ||
                                      item.section ==
                                          DirectorySection.hotSprings) &&
                                  item.menuItems.isNotEmpty)
                                Text(
                                  '${TranslationService.t(item.section == DirectorySection.hotSprings ? 'dir_price_list' : 'dir_menu', lang)} (${item.menuItems.length})',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: item.section ==
                                            DirectorySection.hotSprings
                                        ? const Color(0xFF0891B2)
                                        : const Color(0xFFEA580C),
                                  ),
                                ),
                              if (item.deliveryType != 'none')
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.delivery_dining_rounded,
                                        size: 13,
                                        color: Color(0xFF059669),
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          TranslationService
                                              .translateDeliveryLabel(
                                            item.deliveryType,
                                            lang,
                                            compact: true,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 11,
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
                          if (_matchingDishes.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: _matchingDishes
                                  .map(
                                    (dish) => Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF7ED),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: const Color(0xFFFED7AA)),
                                      ),
                                      child: Text(
                                        '${dish.name} • ${DirectoryActionHelpers.formatTenge(dish.price)}',
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFFC2410C),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                          if (item.paymentMethods.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                const Icon(
                                  Icons.payments_outlined,
                                  size: 13.5,
                                  color: Color(0xFF059669),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item.paymentMethods
                                        .map(
                                          (p) => TranslationService
                                              .translateDirectorySubCategory(
                                            p,
                                            lang,
                                          ),
                                        )
                                        .join(' • '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF047857),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (item.address.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.location_on_outlined,
                                    size: 14, color: Color(0xFF64748B)),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    '${item.address} • ${item.city}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (item.phone.isNotEmpty ||
                    item.whatsapp.isNotEmpty ||
                    item.address.isNotEmpty ||
                    item.twoGisUrl.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (item.phone.isNotEmpty)
                        Expanded(
                          child: _pillButton(
                            icon: Icons.call_rounded,
                            label: TranslationService.t('dir_call', lang),
                            bg: const Color(0xFFEFF6FF),
                            fg: const Color(0xFF2563EB),
                            onTap: () => DirectoryActionHelpers.callPhone(
                                context, item.phone),
                          ),
                        ),
                      if (item.phone.isNotEmpty && item.whatsapp.isNotEmpty)
                        const SizedBox(width: 8),
                      if (item.whatsapp.isNotEmpty)
                        Expanded(
                          child: _pillButton(
                            icon: Icons.chat_rounded,
                            label: TranslationService.t('dir_whatsapp', lang),
                            bg: const Color(0xFFDCFCE7),
                            fg: const Color(0xFF15803D),
                            onTap: () => DirectoryActionHelpers.openWhatsApp(
                              context,
                              item.whatsapp,
                              title: item.title,
                            ),
                          ),
                        ),
                      if ((item.phone.isNotEmpty || item.whatsapp.isNotEmpty) &&
                          (item.address.isNotEmpty || item.twoGisUrl.isNotEmpty))
                        const SizedBox(width: 8),
                      if (item.address.isNotEmpty || item.twoGisUrl.isNotEmpty)
                        Expanded(
                          child: _pillButton(
                            icon: Icons.location_on_outlined,
                            label: TranslationService.t('dir_2gis', lang),
                            bg: const Color(0xFFF1F5F9),
                            fg: const Color(0xFF334155),
                            onTap: () => DirectoryActionHelpers.open2Gis(
                              context,
                              customUrl: item.twoGisUrl,
                              query: query2Gis,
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
      ),
    );
  }

  Widget _thumbFallback() {
    return Container(
      width: 58,
      height: 58,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: item.section.gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Image.asset(
        item.section.assetPath,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          item.section.fallbackIcon,
          color: item.section.accentColor,
          size: 28,
        ),
      ),
    );
  }

  Widget _pillButton({
    required IconData icon,
    required String label,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
