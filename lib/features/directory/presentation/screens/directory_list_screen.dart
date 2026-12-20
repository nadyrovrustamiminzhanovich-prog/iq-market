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
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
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
    } else if (subCat == 'СТО и авто') {
      const autoSet = {
        'СТО и авто',
        'Шиномонтаж',
        'Автомойка',
      };
      return autoSet.contains(item.subCategory) ||
          item.tags.any(autoSet.contains);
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
                      color: selected ? const Color(0xFF2864E8) : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF2864E8)
                            : const Color(0xFFE4E9F2),
                      ),
                    ),
                    child: Text(
                      TranslationService.translateDirectorySubCategory('Все', lang),
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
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
                    color: selected ? const Color(0xFF2864E8) : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF2864E8)
                          : const Color(0xFFE4E9F2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        group.icon,
                        size: 16,
                        color: selected ? Colors.white : const Color(0xFF2864E8),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        TranslationService.t(group.titleKey, lang),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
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
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leadingWidth: 44,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: Color(0xFF172033)),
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
              ),
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: TranslationService.t('dir_fav_only_tooltip', lang),
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            iconSize: 21,
            icon: Icon(
              _onlyFavorites
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: _onlyFavorites
                  ? const Color(0xFFEF4444)
                  : const Color(0xFF667085),
            ),
            onPressed: () => setState(() => _onlyFavorites = !_onlyFavorites),
          ),
          if (UserService.currentUid != null)
            IconButton(
              tooltip: TranslationService.t('dir_my_submissions', lang),
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              iconSize: 21,
              icon: const Icon(Icons.assignment_outlined,
                  color: Color(0xFF667085)),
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
            padding: const EdgeInsets.only(left: 2, right: 10),
            child: Center(
              child: Material(
                color: const Color(0xFF2864E8),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _openSubmit(lang),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add_rounded,
                            size: 15, color: Colors.white),
                        const SizedBox(width: 3),
                        Text(
                          TranslationService.t('dir_add_btn', lang),
                          style: GoogleFonts.inter(
                            fontSize: 12,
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
                        color: Color(0xFF667085)),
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
                            color: Color(0xFF2864E8),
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
                if (widget.section == DirectorySection.masters)
                  _buildMastersGroupedFilters(lang)
                else
                  SizedBox(
                    height: 40,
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
                                horizontal: 13, vertical: 6),
                            decoration: BoxDecoration(
                              color: selected
                                  ? const Color(0xFF2864E8)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(20),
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
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  size: 14, color: Color(0xFF16A879)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  TranslationService.t('dir_moderation_notice', lang),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF667085),
                    height: 1.25,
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
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        DirectoryActionHelpers.capitalizeFirst(
                                          item.title,
                                        ),
                                        style: GoogleFonts.inter(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF172033),
                                          height: 1.2,
                                        ),
                                      ),
                                    ),
                                    if (item.isVerified &&
                                        item.status == 'approved') ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.verified_rounded,
                                        size: 16,
                                        color: Color(0xFF2864E8),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Builder(
                                builder: (_) {
                                  final openStatus = DirectoryScheduleHelpers
                                      .evaluateOpenStatus(
                                    item.workingHours,
                                    is24Hours: item.is24Hours,
                                  );
                                  if (openStatus.isOpen == null) {
                                    return const SizedBox.shrink();
                                  }
                                  final bool isOpen =
                                      openStatus.isOpen == true;
                                  final String label = openStatus.is24Hours
                                      ? '24/7'
                                      : TranslationService.t(
                                          isOpen
                                              ? 'dir_open_now'
                                              : 'dir_closed_now',
                                          lang,
                                        );
                                  final Color fg = isOpen
                                      ? const Color(0xFF16A879)
                                      : const Color(0xFFE11D48);
                                  final Color bg = isOpen
                                      ? const Color(0xFFEAF8F3)
                                      : const Color(0xFFFFF1F2);
                                  return Container(
                                    margin: const EdgeInsets.only(left: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: bg,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (!openStatus.is24Hours) ...[
                                          Container(
                                            width: 5.5,
                                            height: 5.5,
                                            decoration: BoxDecoration(
                                              color: fg,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                        ],
                                        Text(
                                          label,
                                          style: GoogleFonts.inter(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: fg,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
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
                          if (item.description.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              DirectoryActionHelpers.capitalizeFirst(
                                item.description,
                              ),
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                                color: const Color(0xFF667085),
                                height: 1.32,
                              ),
                            ),
                          ],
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
                                        color: const Color(0xFFEEF3FD),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        TranslationService
                                            .translateDirectorySubCategory(
                                                t, lang),
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFF2864E8),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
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
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF172033),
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
                                        size: 14, color: Color(0xFF667085)),
                                    const SizedBox(width: 3),
                                    Flexible(
                                      child: Text(
                                        item.workingHours,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFF667085),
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
                                    fontWeight: FontWeight.w600,
                                    color: item.section.accentColor,
                                  ),
                                ),
                              if (item.hasDelivery)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEAF8F3),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.delivery_dining_rounded,
                                        size: 13,
                                        color: Color(0xFF16A879),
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
                                            color: const Color(0xFF16A879),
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
                                        '${DirectoryActionHelpers.capitalizeFirst(dish.name)} • ${DirectoryActionHelpers.formatTenge(dish.price)}',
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
                                  color: Color(0xFF16A879),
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
                                      color: const Color(0xFF16A879),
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
                                    size: 14, color: Color(0xFF667085)),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    '${DirectoryActionHelpers.capitalizeFirst(item.address)} • ${item.city}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w400,
                                      color: const Color(0xFF667085),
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
                      if (item.whatsapp.isNotEmpty)
                        Expanded(
                          child: _pillButton(
                            icon: Icons.chat_rounded,
                            label: TranslationService.t('dir_whatsapp', lang),
                            bg: const Color(0xFFEAF8F3),
                            fg: const Color(0xFF16A879),
                            onTap: () => DirectoryActionHelpers.openWhatsApp(
                              context,
                              item.whatsapp,
                              title: item.title,
                            ),
                          ),
                        ),
                      if (item.whatsapp.isNotEmpty && item.phone.isNotEmpty)
                        const SizedBox(width: 8),
                      if (item.phone.isNotEmpty)
                        Expanded(
                          child: _pillButton(
                            icon: Icons.call_rounded,
                            label: TranslationService.t('dir_call', lang),
                            bg: const Color(0xFFEEF3FD),
                            fg: const Color(0xFF2864E8),
                            onTap: () => DirectoryActionHelpers.callPhone(
                                context, item.phone),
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
                            fg: const Color(0xFF172033),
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
      child: Center(
        child: DirectorySectionIcon(
          section: item.section,
          size: 30,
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
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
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
    );
  }
}
