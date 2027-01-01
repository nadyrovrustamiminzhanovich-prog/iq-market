import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/my_directory_submissions_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_swipeable_photo_box.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/utils/fuzzy_matcher.dart';
import 'package:iqmarket/utils/search_normalizer.dart';
import 'package:iqmarket/widgets/admin/ad_viewers_sheet.dart';
import 'package:iqmarket/widgets/auth_gate_bottom_sheet.dart';
import 'package:iqmarket/widgets/home/voice_search_bottom_sheet.dart';
import 'package:iqmarket/widgets/whatsapp_icon.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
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
  static const List<List<String>> _applianceConceptGroups = [
    ['холодильник', 'морозильник', 'тоңазытқыш', 'тоңлатқу', 'fridge'],
    ['стиралк', 'стиральн', 'кір жуғыш', 'кир ююш', 'washing'],
    ['кондиционер', 'кондер', 'кондёр', 'сплит', 'фреон'],
  ];

  final TextEditingController _searchController = TextEditingController();
  late final stt.SpeechToText _speech = stt.SpeechToText();
  String _selectedSubCategory = 'Все';
  String? _selectedMastersGroup;
  String _searchQuery = '';
  bool _onlyFavorites = false;
  bool _isLoading = true;
  String? _error;
  List<DirectoryItemModel> _items = [];
  List<DirectoryItemModel> _quickEmergencyStrip = [];

  bool get _isAdmin => StorageService.getString('account_type') == 'admin';

  void _syncCachedViews(DirectoryItemModel item) {
    final cachedViews = DirectoryService.getCachedViews(item.id);
    if (cachedViews != null && cachedViews > item.views && mounted) {
      setState(() {
        _items = _items
            .map((e) =>
                e.id == item.id ? e.copyWith(views: cachedViews) : e)
            .toList();
      });
    }
  }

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
    } else {
      final cached = DirectoryService.getCachedApprovedItems(
        section: widget.section,
        city: widget.initialCity,
      );
      if (cached.isNotEmpty) {
        _items = cached;
        _isLoading = false;
        if (widget.section == DirectorySection.masters) {
          _quickEmergencyStrip = DirectoryService.getCachedApprovedItems(
            section: DirectorySection.emergency,
            city: widget.initialCity,
          ).take(3).toList();
        }
      }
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
        if (_items.isEmpty) {
          _error = e.toString();
        } else {
          _error = null;
        }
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

  bool _matchesSubCategory(DirectoryItemModel item, String subCat) {
    if (subCat == 'Аптека') {
      return item.subCategory == 'Аптека' ||
          item.subCategory == 'Аптека 24/7' ||
          item.tags.contains('Аптека') ||
          item.tags.contains('Аптека 24/7');
    } else if (subCat == 'Лаборатория') {
      const labSet = {
        'Лаборатория',
        'Анализы / Лаборатория',
        'УЗИ и анализы',
        'УЗИ',
        'Анализы',
      };
      return labSet.contains(item.subCategory) ||
          item.tags.any(labSet.contains);
    } else if (subCat == 'Фастфуд') {
      const fastFoodSet = {
        'Фастфуд',
        'Донер и фастфуд',
        'Самса и тандыр',
        'Суши и пицца',
      };
      return fastFoodSet.contains(item.subCategory) ||
          item.tags.any(fastFoodSet.contains);
    } else if (subCat == 'Торты и выпечка') {
      return item.subCategory == 'Торты и выпечка' ||
          item.subCategory == 'Выпечка' ||
          item.tags.contains('Торты и выпечка') ||
          item.tags.contains('Выпечка');
    } else if (subCat == 'Массаж') {
      return item.subCategory == 'Массаж' ||
          item.subCategory == 'Массаж / Массажист' ||
          item.tags.contains('Массаж') ||
          item.tags.contains('Массаж / Массажист');
    } else if (subCat == 'Ветеринария') {
      return item.subCategory == 'Ветеринария' ||
          item.subCategory == 'Ветеринар' ||
          item.tags.contains('Ветеринария') ||
          item.tags.contains('Ветеринар');
    } else if (subCat == 'СТО') {
      const autoSet = {
        'СТО',
        'СТО и авто',
        'Шиномонтаж',
        'Автомойка',
      };
      return autoSet.contains(item.subCategory) ||
          item.tags.any(autoSet.contains);
    } else if (subCat == 'Акимат') {
      return item.subCategory == 'Акимат' ||
          item.subCategory == 'Акимат и ЦОН' ||
          item.tags.contains('Акимат') ||
          item.tags.contains('Акимат и ЦОН');
    } else if (subCat == 'ЦОН') {
      return item.subCategory == 'ЦОН' ||
          item.subCategory == 'Акимат и ЦОН' ||
          item.tags.contains('ЦОН') ||
          item.tags.contains('Акимат и ЦОН');
    } else if (subCat == 'Грузоперевозки / Спецтехника') {
      return item.subCategory == 'Грузоперевозки / Спецтехника' ||
          item.subCategory == 'Грузоперевозки' ||
          item.tags.contains('Грузоперевозки / Спецтехника') ||
          item.tags.contains('Грузоперевозки');
    } else if (subCat == 'Горячие источники и базы отдыха') {
      const mergedSet = {
        'Горячие источники и базы отдыха',
        'Горячие источники',
        'Базы отдыха',
      };
      return mergedSet.contains(item.subCategory) ||
          item.tags.any(mergedSet.contains);
    } else if (subCat == 'Бытовая техника') {
      const applianceSet = {
        'Бытовая техника',
        'Холодильники',
        'Стиральные машины',
        'Кондиционеры',
      };
      return applianceSet.contains(item.subCategory) ||
          item.tags.any(applianceSet.contains);
    } else if (subCat == 'Телефоны и ПК') {
      const phonePcSet = {
        'Телефоны и ПК',
        'Ремонт телефонов и ПК',
      };
      return phonePcSet.contains(item.subCategory) ||
          item.tags.any(phonePcSet.contains);
    }
    return item.subCategory == subCat || item.tags.contains(subCat);
  }

  List<String>? _matchedApplianceGroup(String rawToken) {
    final token = rawToken.toLowerCase().replaceAll('ё', 'е');
    if (token.length < 3) return null;
    for (final group in _applianceConceptGroups) {
      for (final stem in group) {
        final normStem = stem.replaceAll('ё', 'е');
        if (token.startsWith(normStem) || normStem.startsWith(token)) {
          return group;
        }
      }
    }
    return null;
  }

  bool _isApplianceDescriptionHit(String query, DirectoryItemModel item) {
    final target =
        '${item.description} ${item.title} ${item.tags.join(' ')} ${item.subCategory}'
            .toLowerCase()
            .replaceAll('ё', 'е');
    final tokens = query
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9а-яёәғқңөұүһіҗ]+'))
        .where((t) => t.length >= 3)
        .toList();
    if (tokens.isEmpty) return false;
    return tokens.any((token) {
      final group = _matchedApplianceGroup(token);
      if (group == null) return false;
      return group.any((stem) => target.contains(stem.replaceAll('ё', 'е')));
    });
  }

  bool _matchesApplianceSmartQuery(
    String query,
    String hay,
    DirectoryItemModel item,
  ) {
    final tokens = query
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9а-яёәғқңөұүһіҗ]+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return false;
    final target =
        '${item.description} ${item.title} ${item.tags.join(' ')} ${item.subCategory}'
            .toLowerCase()
            .replaceAll('ё', 'е');
    bool anyApplianceHit = false;
    final allMatched = tokens.every((token) {
      if (FuzzyMatcher.isMatch(token, hay)) return true;
      final group = _matchedApplianceGroup(token);
      if (group != null &&
          group.any((stem) => target.contains(stem.replaceAll('ё', 'е')))) {
        anyApplianceHit = true;
        return true;
      }
      return false;
    });
    return allMatched && anyApplianceHit;
  }

  List<DirectoryItemModel> _filteredItems(
      String lang, Set<String> favoriteDirIds) {
    final q = _searchQuery.trim();
    final filtered = _items.where((item) {
      if (_onlyFavorites && !favoriteDirIds.contains(item.id)) {
        return false;
      }
      if (widget.section == DirectorySection.masters) {
        if (_selectedSubCategory != 'Все') {
          if (!_matchesSubCategory(item, _selectedSubCategory)) return false;
        } else if (_selectedMastersGroup != null) {
          final group = DirectorySectionX.mastersGroups
              .where((g) => g.id == _selectedMastersGroup)
              .firstOrNull;
          if (group != null &&
              !group.subCategories
                  .any((cat) => _matchesSubCategory(item, cat))) {
            return false;
          }
        }
      } else if (_selectedSubCategory != 'Все') {
        if (!_matchesSubCategory(item, _selectedSubCategory)) return false;
      }
      if (q.isNotEmpty) {
        final menuText = item.menuItems
            .map((m) => '${m.name} ${m.category} ${m.description}')
            .join(' ');
        final localizedSub =
            TranslationService.translateDirectorySubCategory(item.subCategory, lang);
        final deliveryLabel = item.hasDelivery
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
        if (!FuzzyMatcher.isMatch(q, hay) &&
            !_matchesApplianceSmartQuery(q, hay, item)) {
          return false;
        }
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
        int scoreA = FuzzyMatcher.scoreMatch(
          query: q,
          title: a.title,
          description: a.description,
          category: a.subCategory,
          location: '${a.city} ${a.address}',
          extraText: '${a.tags.join(' ')} $menuA',
        );
        int scoreB = FuzzyMatcher.scoreMatch(
          query: q,
          title: b.title,
          description: b.description,
          category: b.subCategory,
          location: '${b.city} ${b.address}',
          extraText: '${b.tags.join(' ')} $menuB',
        );
        if (_matchesSubCategory(a, 'Бытовая техника') &&
            _isApplianceDescriptionHit(q, a)) {
          scoreA += 80;
        }
        if (_matchesSubCategory(b, 'Бытовая техника') &&
            _isApplianceDescriptionHit(q, b)) {
          scoreB += 80;
        }
        return scoreB.compareTo(scoreA);
      });
    }

    return filtered;
  }

  Widget _buildMastersGroupedFilters(String lang) {
    final activeGroup = _selectedMastersGroup == null
        ? null
        : DirectorySectionX.mastersGroups
            .where((g) => g.id == _selectedMastersGroup)
            .firstOrNull;
    final subCats =
        activeGroup == null ? const <String>[] : ['Все', ...activeGroup.subCategories];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: DirectorySectionX.mastersGroups.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              if (index == 0) {
                final selected = _selectedMastersGroup == null;
                return GestureDetector(
                  onTap: () => setState(() {
                    _selectedMastersGroup = null;
                    _selectedSubCategory = 'Все';
                  }),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF2563EB)
                          : const Color(0xFFF2F6FE),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      TranslationService.translateDirectorySubCategory('Все', lang),
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? Colors.white : const Color(0xFF172033),
                      ),
                    ),
                  ),
                );
              }

              final group = DirectorySectionX.mastersGroups[index - 1];
              final selected = _selectedMastersGroup == group.id;
              return GestureDetector(
                onTap: () => setState(() {
                  _selectedMastersGroup = group.id;
                  _selectedSubCategory = 'Все';
                }),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF2563EB)
                        : const Color(0xFFF2F6FE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        group.icon,
                        size: 16,
                        color: selected ? Colors.white : const Color(0xFF2563EB),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        TranslationService.t(group.titleKey, lang),
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected
                              ? Colors.white
                              : const Color(0xFF172033),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (activeGroup != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: subCats.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = subCats[index];
                final selected = cat == _selectedSubCategory;
                return GestureDetector(
                  onTap: () => setState(() => _selectedSubCategory = cat),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFEEF3FD)
                          : const Color(0xFFF4F7FC),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF2864E8)
                            : const Color(0xFFE4E9F2),
                      ),
                    ),
                    child: Text(
                      TranslationService.translateDirectorySubCategory(
                        cat,
                        lang,
                      ),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? const Color(0xFF2864E8)
                            : const Color(0xFF667085),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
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
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.white,
        leadingWidth: 44,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: Color(0xFF2563EB),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              widget.section.flatTitle(lang),
              maxLines: 1,
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF172033),
                letterSpacing: -0.3,
              ),
            ),
          ),
        ),
        actions: [
          Tooltip(
            message: TranslationService.t('dir_fav_only_tooltip', lang),
            child: Material(
              color: _onlyFavorites
                  ? const Color(0xFFFFEBF0)
                  : const Color(0xFFF2F6FE),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _onlyFavorites = !_onlyFavorites),
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(
                    _onlyFavorites
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 19,
                    color: _onlyFavorites
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF172033),
                  ),
                ),
              ),
            ),
          ),
          if (UserService.currentUid != null) ...[
            const SizedBox(width: 6),
            Tooltip(
              message: TranslationService.t('dir_my_submissions', lang),
              child: Material(
                color: const Color(0xFFF2F6FE),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MyDirectorySubmissionsScreen(),
                      ),
                    );
                  },
                  child: const SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.assignment_outlined,
                      size: 19,
                      color: Color(0xFF172033),
                    ),
                  ),
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(left: 6, right: 14),
            child: Center(
              child: Material(
                color: const Color(0xFFEEF4FF),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openSubmit(lang),
                  child: SizedBox(
                    height: 36,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            TranslationService.t('dir_add_btn', lang),
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2563EB),
                            ),
                          ),
                        ],
                      ),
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
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F5FA),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE8EEF7)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        PhosphorIconsRegular.magnifyingGlass,
                        color: Color(0xFF94A3B8),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _searchQuery = v),
                          style: GoogleFonts.inter(
                            fontSize: 14.5,
                            color: const Color(0xFF172033),
                          ),
                          decoration: InputDecoration(
                            hintText: TranslationService.t(
                              widget.section == DirectorySection.cafe
                                  ? 'dir_search_cafe_hint'
                                  : widget.section == DirectorySection.medicine
                                      ? 'dir_search_med_hint'
                                      : widget.section ==
                                              DirectorySection.autoServices
                                          ? 'dir_search_auto_hint'
                                          : widget.section ==
                                                  DirectorySection.masters
                                              ? 'dir_search_masters_hint'
                                              : widget.section ==
                                                      DirectorySection.emergency
                                                  ? 'dir_search_emerg_hint'
                                                  : widget.section ==
                                                          DirectorySection
                                                              .hotSprings
                                                      ? 'dir_search_hotsprings_hint'
                                                      : widget.section ==
                                                              DirectorySection
                                                                  .hotels
                                                          ? 'dir_search_hotels_hint'
                                                          : widget.section ==
                                                                  DirectorySection
                                                                      .flowers
                                                              ? 'dir_search_flowers_hint'
                                                              : 'dir_search_hint',
                              lang,
                            ),
                            hintStyle: GoogleFonts.inter(
                              fontSize: 14.5,
                              color: const Color(0xFF94A3B8),
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: Color(0xFF94A3B8),
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                        ),
                      IconButton(
                        icon: const Icon(
                          PhosphorIconsRegular.microphone,
                          color: Color(0xFF172033),
                          size: 20,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _listen(lang),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (widget.section == DirectorySection.masters)
                  _buildMastersGroupedFilters(lang)
                else
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: subCats.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = subCats[index];
                        final selected = cat == _selectedSubCategory;
                        return GestureDetector(
                          onTap: () =>
                              setState(() => _selectedSubCategory = cat),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? const Color(0xFF2563EB)
                                  : const Color(0xFFF2F6FE),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              TranslationService.translateDirectorySubCategory(
                                cat,
                                lang,
                              ),
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: selected
                                    ? Colors.white
                                    : const Color(0xFF172033),
                              ),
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
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: widget.section.gradientColors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Center(
                    child: DirectorySectionIcon(
                      section: widget.section,
                      size: 42,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  TranslationService.t('dir_empty_title', lang),
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF172033),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  TranslationService.t('dir_empty_sub', lang),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF667085),
                  ),
                ),
              ],
            ),
          )
        else
          ...visibleItems.map((item) =>
              widget.section == DirectorySection.emergency
                  ? _EmergencyDirectoryRow(
                      item: item,
                      lang: lang,
                      isAdmin: _isAdmin,
                      onViewsTap: _isAdmin
                          ? () => AdViewersSheet.showForDirectory(
                                context,
                                item: item,
                                lang: lang,
                              )
                          : null,
                      onTap: () async {
                        final changed = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DirectoryDetailScreen(
                              item: item,
                              initialMenuSearch: _searchQuery.trim(),
                            ),
                          ),
                        );
                        if (!mounted) return;
                        if (changed == true) {
                          _loadData(forceRefresh: true);
                        } else if (_isAdmin) {
                          _syncCachedViews(item);
                        }
                      },
                    )
                  : _DirectoryItemCard(
                      item: item,
                      lang: lang,
                      isAdmin: _isAdmin,
                      onViewsTap: _isAdmin
                          ? () => AdViewersSheet.showForDirectory(
                                context,
                                item: item,
                                lang: lang,
                              )
                          : null,
                      onTap: () async {
                        final changed = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DirectoryDetailScreen(
                              item: item,
                              initialMenuSearch: _searchQuery.trim(),
                            ),
                          ),
                        );
                        if (!mounted) return;
                        if (changed == true) {
                          _loadData(forceRefresh: true);
                        } else if (_isAdmin) {
                          _syncCachedViews(item);
                        }
                      },
                    )),
      ],
    );
  }

  Widget _buildQuickEmergencyStrip(String lang) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF3FD),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD4E1FA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded,
                  size: 18, color: Color(0xFFF59E0B)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  TranslationService.t('dir_important_strip_title', lang),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF172033),
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2864E8),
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
                        border: Border.all(color: const Color(0xFFE4E9F2)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              e.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF172033),
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Icon(Icons.call_rounded,
                              size: 13, color: Color(0xFF2864E8)),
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
  final VoidCallback onTap;
  final bool isAdmin;
  final VoidCallback? onViewsTap;

  const _DirectoryItemCard({
    required this.item,
    required this.lang,
    required this.onTap,
    this.isAdmin = false,
    this.onViewsTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isNarrow = MediaQuery.sizeOf(context).width < 360;
    final double thumbSize = isNarrow ? 78 : 86;
    final String query2Gis = '${item.city} ${item.address} ${item.title}'.trim();
    final String subCatLabel = TranslationService.translateDirectorySubCategory(
      item.subCategory,
      lang,
    );
    final String hoursText = item.workingHours.trim().isNotEmpty
        ? item.workingHours.trim()
        : (item.is24Hours
            ? TranslationService.translateDirectorySubCategory(
                'Круглосуточно 24/7',
                lang,
              )
            : '');
    final String addressTrim = item.address.trim();
    final String cityTrim = item.city.trim();
    final String addressText = addressTrim.isNotEmpty && cityTrim.isNotEmpty
        ? '${DirectoryActionHelpers.capitalizeFirst(addressTrim)} • $cityTrim'
        : (addressTrim.isNotEmpty
            ? DirectoryActionHelpers.capitalizeFirst(addressTrim)
            : cityTrim);
    final openStatus = DirectoryScheduleHelpers.evaluateOpenStatus(
      item.workingHours,
      is24Hours: item.is24Hours,
    );
    final bool hasStatus = openStatus.isOpen != null;
    final bool isOpen = openStatus.isOpen == true;
    final bool isOnBreak = openStatus.isOnBreak;
    final Color statusColor = isOnBreak
        ? const Color(0xFFD97706)
        : (isOpen ? const Color(0xFF16A879) : const Color(0xFFEF4444));
    final bool hasRating = item.ratingAvg > 0 && item.reviewsCount > 0;
    final bool hasPhone = item.phone.trim().isNotEmpty;
    final bool hasWa = item.whatsapp.trim().isNotEmpty;
    final bool has2Gis = addressTrim.isNotEmpty || item.twoGisUrl.trim().isNotEmpty;

    final Widget thumbBase = DirectorySwipeablePhotoBox(
      photos: item.photos,
      borderRadius: BorderRadius.circular(14),
      fallback: _thumbFallback(thumbSize),
      dotsAlignment: (isAdmin && !item.id.startsWith('default_'))
          ? Alignment.bottomLeft
          : Alignment.bottomCenter,
      onTap: item.photos.isNotEmpty
          ? (idx) {
              AppHaptics.light();
              DirectoryPhotoViewer.openUrls(
                context,
                item.photos,
                initialIndex: idx,
                title: item.title,
              );
            }
          : null,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: thumbSize,
                      height: thumbSize,
                      child: Stack(
                        children: [
                          Positioned.fill(child: thumbBase),
                          if (hasRating)
                            Positioned(
                              top: 5,
                              left: 5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5.5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.94),
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.12),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 12,
                                      color: Color(0xFFF5B014),
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      item.ratingAvg.toStringAsFixed(1),
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF172033),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (isAdmin && !item.id.startsWith('default_'))
                            Positioned(
                              bottom: 5,
                              right: 5,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  AppHaptics.light();
                                  onViewsTap?.call();
                                },
                                child: Container(
                                  key: ValueKey(
                                      'directory_list_admin_views_${item.id}'),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color:
                                        Colors.black.withValues(alpha: 0.62),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.25),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.visibility_outlined,
                                        color: Colors.white,
                                        size: 11,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        '${item.views}',
                                        style: GoogleFonts.inter(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          height: 1.1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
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
                                  DirectoryActionHelpers.capitalizeFirst(
                                    item.title,
                                  ),
                                  maxLines: 2,
                                  softWrap: true,
                                  style: GoogleFonts.inter(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF172033),
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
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
                                      padding: const EdgeInsets.all(2),
                                      child: Icon(
                                        isFav
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        size: 21,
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
                          if (hasStatus || subCatLabel.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 3,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (hasStatus)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: statusColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 4.5),
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            isOnBreak
                                                ? TranslationService.t(
                                                    'dir_on_break',
                                                    lang,
                                                  )
                                                : TranslationService.t(
                                                    isOpen
                                                        ? 'dir_open_now'
                                                        : 'dir_closed_now',
                                                    lang,
                                                  ),
                                            maxLines: 1,
                                            style: GoogleFonts.inter(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w500,
                                              color: statusColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (hasStatus && openStatus.is24Hours)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5FD),
                                      borderRadius: BorderRadius.circular(10),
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
                                if (subCatLabel.isNotEmpty)
                                  Text(
                                    hasStatus ? '• $subCatLabel' : subCatLabel,
                                    maxLines: 2,
                                    softWrap: true,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w400,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          if (hoursText.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              hoursText,
                              maxLines: 2,
                              softWrap: true,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                color: const Color(0xFF334155),
                                height: 1.25,
                              ),
                            ),
                          ],
                          if (addressText.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              addressText,
                              maxLines: 2,
                              softWrap: true,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                color: const Color(0xFF64748B),
                                height: 1.25,
                              ),
                            ),
                          ],
                          if (item.section == DirectorySection.hotSprings ||
                              item.section == DirectorySection.hotels ||
                              item.section == DirectorySection.flowers)
                            Builder(
                              builder: (_) {
                                final prices = item.menuItems
                                    .where((m) => m.price > 0)
                                    .map((m) => m.price)
                                    .toList();
                                if (prices.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                prices.sort();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '${TranslationService.t('dir_from_price_prefix', lang)} ${DirectoryActionHelpers.formatTenge(prices.first)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF172033),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (hasPhone || hasWa || has2Gis) ...[
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      if (hasPhone)
                        Expanded(
                          child: _pillButton(
                            icon: Icons.call_rounded,
                            label: TranslationService.t('dir_call', lang),
                            bg: const Color(0xFFE8F1FE),
                            fg: const Color(0xFF2563EB),
                            borderColor: const Color(0xFFC7DCFD),
                            onTap: () => DirectoryActionHelpers.callPhones(
                              context,
                              item.allPhones,
                              lang: lang,
                            ),
                          ),
                        )
                      else if (hasWa)
                        Expanded(
                          child: _pillButton(
                            leading: const WhatsAppIcon(size: 18),
                            label: TranslationService.t('dir_whatsapp', lang),
                            bg: const Color(0xFFE7F8EE),
                            fg: const Color(0xFF15803D),
                            borderColor: const Color(0xFFBBEAD0),
                            onTap: () => DirectoryActionHelpers.openWhatsApp(
                              context,
                              item.whatsapp,
                              title: item.title,
                            ),
                          ),
                        )
                      else if (has2Gis)
                        Expanded(
                          child: _pillButton(
                            icon: Icons.location_on_rounded,
                            label: TranslationService.t('dir_2gis', lang),
                            bg: const Color(0xFFE8F1FE),
                            fg: const Color(0xFF2563EB),
                            borderColor: const Color(0xFFC7DCFD),
                            onTap: () => DirectoryActionHelpers.open2Gis(
                              context,
                              customUrl: item.twoGisUrl,
                              query: query2Gis,
                            ),
                          ),
                        ),
                      if (hasPhone && hasWa) ...[
                        const SizedBox(width: 8),
                        Tooltip(
                          message: TranslationService.t('dir_whatsapp', lang),
                          child: Material(
                            key: const ValueKey('dir_card_wa_btn'),
                            color: const Color(0xFFE7F8EE),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: Color(0xFFBBEAD0)),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => DirectoryActionHelpers.openWhatsApp(
                                context,
                                item.whatsapp,
                                title: item.title,
                              ),
                              child: const SizedBox(
                                width: 44,
                                height: 42,
                                child: Center(
                                  child: WhatsAppIcon(size: 24),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      if ((hasPhone || hasWa) && has2Gis) ...[
                        const SizedBox(width: 8),
                        Tooltip(
                          message: TranslationService.t('dir_2gis', lang),
                          child: Material(
                            key: const ValueKey('dir_card_2gis_btn'),
                            color: const Color(0xFFE8F1FE),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: Color(0xFFC7DCFD)),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => DirectoryActionHelpers.open2Gis(
                                context,
                                customUrl: item.twoGisUrl,
                                query: query2Gis,
                              ),
                              child: const _MiniMapBadge(),
                            ),
                          ),
                        ),
                      ],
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

  Widget _thumbFallback(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEDF1F7)),
      ),
      child: Center(
        child: DirectorySectionIcon(
          section: item.section,
          size: size * 0.62,
        ),
      ),
    );
  }

  Widget _pillButton({
    IconData? icon,
    Widget? leading,
    required String label,
    required Color bg,
    required Color fg,
    Color? borderColor,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 42,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: borderColor != null
              ? BorderSide(color: borderColor)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (leading != null)
                  leading
                else if (icon != null)
                  Icon(icon, size: 15, color: fg),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 13,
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
    );
  }
}

/// Компактная спокойная иконка 2GIS для квадратной кнопки на карточке списка.
class _MiniMapBadge extends StatelessWidget {
  const _MiniMapBadge();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 46,
      height: 42,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  size: 17,
                  color: Color(0xFF2563EB),
                ),
                Text(
                  '2GIS',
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
    );
  }
}

/// Компактная строка телефонного справочника для раздела «Справочник».
class _EmergencyDirectoryRow extends StatelessWidget {
  final DirectoryItemModel item;
  final String lang;
  final VoidCallback onTap;
  final bool isAdmin;
  final VoidCallback? onViewsTap;

  const _EmergencyDirectoryRow({
    required this.item,
    required this.lang,
    required this.onTap,
    this.isAdmin = false,
    this.onViewsTap,
  });

  @override
  Widget build(BuildContext context) {
    final String addressTrim = item.address.trim();
    final String hoursText = item.workingHours.trim().isNotEmpty
        ? item.workingHours.trim()
        : (item.is24Hours
            ? TranslationService.translateDirectorySubCategory(
                'Круглосуточно 24/7',
                lang,
              )
            : '');
    final String fallbackSub = TranslationService.translateDirectorySubCategory(
      item.subCategory,
      lang,
    );
    final List<String> subParts = [
      addressTrim.isNotEmpty
          ? DirectoryActionHelpers.capitalizeFirst(addressTrim)
          : fallbackSub,
      if (hoursText.isNotEmpty) hoursText,
    ];
    final String subLine = subParts.join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEF2F8)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  height: 56,
                  child: DirectorySwipeablePhotoBox(
                    photos: item.photos,
                    borderRadius: BorderRadius.circular(12),
                    fallback: _thumbFallback(),
                    onTap: item.photos.isNotEmpty
                        ? (idx) {
                            AppHaptics.light();
                            DirectoryPhotoViewer.openUrls(
                              context,
                              item.photos,
                              initialIndex: idx,
                              title: item.title,
                            );
                          }
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        DirectoryActionHelpers.capitalizeFirst(item.title),
                        maxLines: 2,
                        softWrap: true,
                        style: GoogleFonts.inter(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF172033),
                          height: 1.2,
                        ),
                      ),
                      if (subLine.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subLine,
                          maxLines: 2,
                          softWrap: true,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: const Color(0xFF64748B),
                            height: 1.2,
                          ),
                        ),
                      ],
                      if (item.phone.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          item.phone.trim(),
                          maxLines: 2,
                          softWrap: true,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF2563EB),
                            height: 1.2,
                          ),
                        ),
                      ],
                      if (isAdmin && !item.id.startsWith('default_')) ...[
                        const SizedBox(height: 5),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            AppHaptics.light();
                            onViewsTap?.call();
                          },
                          child: Container(
                            key: ValueKey(
                                'directory_list_admin_views_${item.id}'),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: const Color(0xFFBFDBFE)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.visibility_outlined,
                                  size: 13,
                                  color: Color(0xFF2864E8),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${item.views}',
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF2864E8),
                                    height: 1.1,
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 13,
                                  color: Color(0xFF2864E8),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (item.phone.trim().isNotEmpty)
                  Material(
                    color: const Color(0xFFE8F1FE),
                    shape: const CircleBorder(
                      side: BorderSide(color: Color(0xFFC7DCFD)),
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => DirectoryActionHelpers.callPhones(
                        context,
                        item.allPhones,
                        lang: lang,
                      ),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.call_rounded,
                          size: 20,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ),
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: Color(0xFF94A3B8),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _thumbFallback() {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F6FE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3ECFC)),
      ),
      child: Center(
        child: DirectorySectionIcon(
          section: item.section,
          size: 26,
          colorOverride: const Color(0xFF2563EB),
        ),
      ),
    );
  }
}
