import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_swipeable_photo_box.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/utils/fuzzy_matcher.dart';
import 'package:iqmarket/utils/search_normalizer.dart';
import 'package:iqmarket/widgets/admin/ad_viewers_sheet.dart';
import 'package:iqmarket/widgets/home/voice_search_bottom_sheet.dart';
import 'package:iqmarket/widgets/whatsapp_icon.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Глобальный поиск по ВСЕМ организациям и услугам Справочника
/// (Кафе и еда, Медицина, Автоуслуги, Мастера, Базы отдыха, Справочник).
class DirectoryGlobalSearchScreen extends StatefulWidget {
  final String initialCity;
  final String initialQuery;
  final List<DirectoryItemModel>? initialItems;

  const DirectoryGlobalSearchScreen({
    super.key,
    this.initialCity = 'Все',
    this.initialQuery = '',
    this.initialItems,
  });

  @override
  State<DirectoryGlobalSearchScreen> createState() =>
      _DirectoryGlobalSearchScreenState();
}

class _DirectoryGlobalSearchScreenState
    extends State<DirectoryGlobalSearchScreen> {
  static const List<List<String>> _applianceConceptGroups = [
    ['холодильник', 'морозильник', 'тоңазытқыш', 'тоңлатқу', 'fridge'],
    ['стиралк', 'стиральн', 'кір жуғыш', 'кир ююш', 'washing'],
    ['кондиционер', 'кондер', 'кондёр', 'сплит', 'фреон'],
  ];

  late final TextEditingController _searchController;
  late final stt.SpeechToText _speech = stt.SpeechToText();
  DirectorySection? _selectedSection;
  String _searchQuery = '';
  bool _isLoading = true;
  String? _error;
  List<DirectoryItemModel> _allItems = [];

  bool get _isAdmin => StorageService.getString('account_type') == 'admin';

  void _syncCachedViews(DirectoryItemModel item) {
    final cachedViews = DirectoryService.getCachedViews(item.id);
    if (cachedViews != null && cachedViews > item.views && mounted) {
      setState(() {
        _allItems = _allItems
            .map((e) =>
                e.id == item.id ? e.copyWith(views: cachedViews) : e)
            .toList();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _searchQuery = widget.initialQuery;
    _searchController = TextEditingController(text: widget.initialQuery);
    SearchNormalizer.ensureLoaded().then((_) {
      if (mounted && _searchQuery.trim().isNotEmpty) {
        setState(() {});
      }
    });
    if (widget.initialItems != null) {
      _allItems = widget.initialItems!;
      _isLoading = false;
    } else {
      final cached = DirectoryService.getCachedApprovedItems(
        section: null,
        city: widget.initialCity,
      );
      if (cached.isNotEmpty) {
        _allItems = cached;
        _isLoading = false;
      }
      _loadAll();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAll({bool forceRefresh = false}) async {
    setState(() {
      if (_allItems.isEmpty) _isLoading = true;
      _error = null;
    });
    try {
      final list = await DirectoryService.getApprovedItems(
        section: null,
        city: widget.initialCity,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _allItems = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (_allItems.isEmpty) {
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
        _searchQuery = result.trim();
        _searchController.text = _searchQuery;
      });
    }
  }

  bool _matchesSmartAppliance(DirectoryItemModel item, String queryLower) {
    if (item.section != DirectorySection.masters) return false;
    final haystack = '${item.title} ${item.description} ${item.tags.join(' ')}'
        .toLowerCase();
    for (final group in _applianceConceptGroups) {
      final matchesGroupQuery = group.any((term) => queryLower.contains(term));
      if (matchesGroupQuery &&
          (item.subCategory == 'Бытовая техника' ||
              group.any((term) => haystack.contains(term)))) {
        return true;
      }
    }
    return false;
  }

  List<DirectoryItemModel> _filteredItems() {
    final q = _searchQuery.trim();
    final qLower = q.toLowerCase();

    return _allItems.where((item) {
      if (_selectedSection != null && item.section != _selectedSection) {
        return false;
      }
      if (q.isEmpty) return true;

      final menuText = item.menuItems
          .map((m) => '${m.name} ${m.category} ${m.description}')
          .join(' ');
      final haystack = [
        item.title,
        item.subCategory,
        item.section.flatTitle('Русский'),
        item.description,
        item.tags.join(' '),
        item.address,
        item.city,
        menuText,
      ].join(' ');

      if (FuzzyMatcher.isMatch(q, haystack)) return true;
      if (_matchesSmartAppliance(item, qLower)) return true;
      return false;
    }).toList();
  }

  List<DirectoryMenuItem> _matchingDishes(DirectoryItemModel item) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty || item.menuItems.isEmpty) return const [];
    return item.menuItems
        .where((m) =>
            m.name.toLowerCase().contains(q) ||
            m.description.toLowerCase().contains(q))
        .take(3)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<AppConfigProvider>(context).language;
    final items = _filteredItems();

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        leadingWidth: 44,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: AppColors.textDark,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            TranslationService.t('dir_search_all_title', lang),
            maxLines: 1,
            style: GoogleFonts.inter(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              children: [
                Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.bgLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: TextField(
                    controller: _searchController,
                    autofocus: widget.initialItems == null,
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    style: GoogleFonts.inter(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textDark,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                      prefixIcon: const Icon(
                        PhosphorIconsRegular.magnifyingGlass,
                        size: 19,
                        color: AppColors.subtextLight,
                      ),
                      hintText:
                          TranslationService.t('dir_search_all_hint', lang),
                      hintStyle: GoogleFonts.inter(
                        fontSize: 13.5,
                        color: AppColors.subtextLight,
                      ),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_searchQuery.isNotEmpty)
                            IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppColors.subtextLight,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          IconButton(
                            onPressed: () => _listen(lang),
                            icon: const Icon(
                              PhosphorIconsRegular.microphone,
                              size: 19,
                              color: AppColors.primary,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _sectionChip(
                        label: TranslationService.t('all', lang),
                        selected: _selectedSection == null,
                        color: AppColors.primary,
                        onTap: () => setState(() => _selectedSection = null),
                      ),
                      for (final sec in DirectorySection.values) ...[
                        const SizedBox(width: 8),
                        _sectionChip(
                          label: sec.flatTitle(lang),
                          selected: _selectedSection == sec,
                          color: sec.accentColor,
                          onTap: () => setState(() => _selectedSection = sec),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                TranslationService.t(
                                    'dir_reviews_load_err', lang),
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  color: AppColors.subtextLight,
                                ),
                              ),
                              TextButton(
                                onPressed: () => _loadAll(forceRefresh: true),
                                child: Text(
                                  TranslationService.t('try_again', lang),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : items.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    PhosphorIconsRegular.magnifyingGlass,
                                    size: 46,
                                    color: Color(0xFFCBD5E1),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    TranslationService.t(
                                        'dir_empty_title', lang),
                                    style: GoogleFonts.inter(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () => _loadAll(forceRefresh: true),
                            color: AppColors.primary,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                              itemCount: items.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final item = items[index];
                                return _GlobalSearchResultCard(
                                  item: item,
                                  lang: lang,
                                  matchingDishes: _matchingDishes(item),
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
                                          initialMenuSearch:
                                              _searchQuery.trim(),
                                        ),
                                      ),
                                    );
                                    if (!mounted) return;
                                    if (changed == true) {
                                      _loadAll(forceRefresh: true);
                                    } else if (_isAdmin) {
                                      _syncCachedViews(item);
                                    }
                                  },
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _sectionChip({
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? color : AppColors.bgLight,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? color : AppColors.borderLight,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textDark,
            ),
          ),
        ),
      ),
    );
  }
}

class _GlobalSearchResultCard extends StatelessWidget {
  final DirectoryItemModel item;
  final String lang;
  final List<DirectoryMenuItem> matchingDishes;
  final VoidCallback onTap;
  final bool isAdmin;
  final VoidCallback? onViewsTap;

  const _GlobalSearchResultCard({
    required this.item,
    required this.lang,
    required this.matchingDishes,
    required this.onTap,
    this.isAdmin = false,
    this.onViewsTap,
  });

  @override
  Widget build(BuildContext context) {
    final openStatus = DirectoryScheduleHelpers.evaluateOpenStatus(
      item.workingHours,
      is24Hours: item.is24Hours,
    );

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 68,
                    height: 68,
                    child: DirectorySwipeablePhotoBox(
                      photos: item.photos,
                      borderRadius: BorderRadius.circular(14),
                      fallback: _sectionPlaceholder(),
                      onTap: item.photos.isNotEmpty
                          ? (idx) => DirectoryPhotoViewer.openUrls(
                                context,
                                item.photos,
                                initialIndex: idx,
                                title: item.title,
                              )
                          : null,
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
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      DirectoryActionHelpers.capitalizeFirst(
                                        item.title,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark,
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (openStatus.isOpen != null)
                              _statusPill(openStatus),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: item.section.gradientColors.first,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                item.section.flatTitle(lang),
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: item.section.accentColor,
                                ),
                              ),
                            ),
                            if (item.reviewsCount > 0)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 14,
                                    color: AppColors.warning,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    item.ratingAvg.toStringAsFixed(1),
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                ],
                              ),
                            if (isAdmin && !item.id.startsWith('default_'))
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  AppHaptics.light();
                                  onViewsTap?.call();
                                },
                                child: Container(
                                  key: ValueKey(
                                      'directory_search_admin_views_${item.id}'),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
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
                                        size: 12.5,
                                        color: Color(0xFF2864E8),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        '${item.views}',
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF2864E8),
                                          height: 1.1,
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 12.5,
                                        color: Color(0xFF2864E8),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (item.address.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${DirectoryActionHelpers.capitalizeFirst(item.address)} • ${item.city}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: AppColors.subtextLight,
                            ),
                          ),
                        ],
                        if (matchingDishes.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: matchingDishes
                                .map(
                                  (d) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF6EB),
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Text(
                                      '${DirectoryActionHelpers.capitalizeFirst(d.name)} • ${DirectoryActionHelpers.formatTenge(d.price)}',
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFFC26A18),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (item.whatsapp.isNotEmpty || item.phone.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (item.whatsapp.isNotEmpty)
                      Expanded(
                        child: _quickBtn(
                          leading: const WhatsAppIcon(size: 17),
                          label: TranslationService.t('dir_whatsapp', lang),
                          bg: const Color(0xFFE7F8EE),
                          fg: AppColors.success,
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
                        child: _quickBtn(
                          icon: Icons.call_rounded,
                          label: TranslationService.t('dir_call', lang),
                          bg: AppColors.primaryLight,
                          fg: AppColors.primary,
                          onTap: () => DirectoryActionHelpers.callPhone(
                            context,
                            item.phone,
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

  Widget _sectionPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: item.section.gradientColors,
        ),
      ),
      child: Center(
        child: DirectorySectionIcon(section: item.section, size: 28),
      ),
    );
  }

  Widget _statusPill(DirectoryOpenStatus status) {
    final bool open = status.isOpen == true;
    final bool onBreak = status.isOnBreak;
    final String label = status.is24Hours
        ? '24/7'
        : (onBreak
            ? TranslationService.t('dir_on_break', lang)
            : TranslationService.t(
                open ? 'dir_open_now' : 'dir_closed_now',
                lang,
              ));
    final Color fg = onBreak
        ? const Color(0xFFD97706)
        : (open ? AppColors.success : AppColors.danger);
    final Color bg = onBreak
        ? const Color(0xFFFEF3C7)
        : (open ? AppColors.successLight : AppColors.dangerLight);

    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }

  Widget _quickBtn({
    IconData? icon,
    Widget? leading,
    required String label,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null)
                leading
              else if (icon != null)
                Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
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
    );
  }
}
