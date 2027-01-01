import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/widgets/category_3d_icon.dart';

class CategorySelector extends StatelessWidget {
  final List<CategoryModel> categories;
  final String selectedCategoryId;
  final String? selectedSubCategoryId;
  final Function(String categoryId) onCategorySelected;
  final Function(String? subCategoryId) onSubCategorySelected;

  final bool isAutoDetected;
  final bool isRequired;
  final String? errorText;

  const CategorySelector({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    this.selectedSubCategoryId,
    required this.onCategorySelected,
    required this.onSubCategorySelected,
    this.isAutoDetected = false,
    this.isRequired = false,
    this.errorText,
  });

  String _autoBadgeLabel(String lang) {
    if (lang == 'Қазақша') return 'Автотаңдау';
    if (lang == 'Уйғурчә') return 'Автоталлаш';
    return 'Автовыбор';
  }

  @override
  Widget build(BuildContext context) {
    final config = Provider.of<AppConfigProvider>(context);
    final lang = config.language;

    final selectedCat = categories.firstWhere(
      (c) => c.id == selectedCategoryId,
      orElse: () => CategoryModel(
        id: '',
        ru: '',
        kz: '',
        ug: '',
        icon: Icons.error,
        color: Colors.transparent,
      ),
    );

    final bool hasSubcategories = selectedCategoryId != 'all' &&
        selectedCategoryId.isNotEmpty &&
        selectedCat.id.isNotEmpty &&
        selectedCat.subCategories != null &&
        selectedCat.subCategories!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _showAllCategoriesBottomSheet(context, categories, selectedCategoryId, lang),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    TranslationService.t('category_label', lang),
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  if (isRequired)
                    const Text(
                      ' *',
                      style: TextStyle(
                        color: Color(0xFFE11D48),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: Color(0xFF2864E8),
                  ),
                ],
              ),
            ),
            const Spacer(),
            if (isAutoDetected && selectedCategoryId != 'all' && selectedCategoryId.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF8F3),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF16A879).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome, color: Color(0xFF16A879), size: 13),
                    const SizedBox(width: 4),
                    Text(
                      _autoBadgeLabel(lang),
                      style: GoogleFonts.inter(
                        color: const Color(0xFF16A879),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: errorText != null ? const EdgeInsets.all(4) : EdgeInsets.zero,
          decoration: errorText != null
              ? BoxDecoration(
                  color: const Color(0xFFFFF5F5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFE11D48),
                    width: 1.5,
                  ),
                )
              : null,
          child: SizedBox(
            height: 48,
            child: Stack(
            children: [
              ListView(
                padding: const EdgeInsets.only(right: 36),
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                children: [
              GestureDetector(
                onTap: () => _showAllCategoriesBottomSheet(context, categories, selectedCategoryId, lang),
                child: Container(
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFF1F5F9), width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Category3dIcon(
                        categoryId: 'Все',
                        fallbackIcon: Icons.grid_view_rounded,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        TranslationService.t('all_categories_title', lang),
                        style: GoogleFonts.inter(
                          color: const Color(0xFF334155),
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ...categories.map<Widget>((cat) {
                final isSelected = selectedCategoryId == cat.id;
                return GestureDetector(
                  onTap: () => onCategorySelected(cat.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFEEF3FD) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected ? const Color(0xFF2864E8) : const Color(0xFFF1F5F9),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Category3dIcon(
                          categoryId: cat.id,
                          fallbackIcon: cat.icon,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          CategoryData.getCategoryName(cat, lang),
                          style: GoogleFonts.inter(
                            color: isSelected ? const Color(0xFF2864E8) : const Color(0xFF334155),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFD4E1FA),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _showAllCategoriesBottomSheet(
                          context,
                          categories,
                          selectedCategoryId,
                          lang,
                        ),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: Color(0xFF2864E8),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Text(
              errorText!,
              maxLines: 2,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFE11D48),
              ),
            ),
          ),
        ],
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          child: hasSubcategories
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 14),
                    Text(
                      TranslationService.t('subcategory_label', lang),
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 38,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: selectedCat.subCategories!.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final sub = selectedCat.subCategories![index];
                          final isSelected = selectedSubCategoryId == sub.id;
                          return GestureDetector(
                            onTap: () => onSubCategorySelected(isSelected ? null : sub.id),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFF2864E8).withValues(alpha: 0.12)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected ? const Color(0xFF2864E8) : Colors.grey[300]!,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  CategoryData.getSubCategoryName(sub, lang),
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected ? const Color(0xFF2864E8) : Colors.grey[700],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                )
              : const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }

  void _showAllCategoriesBottomSheet(
    BuildContext context,
    List<CategoryModel> categories,
    String selectedId,
    String lang,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _AllCategoriesSheet(
        categories: categories,
        selectedCategoryId: selectedId,
        selectedSubCategoryId: selectedSubCategoryId,
        lang: lang,
        onCategorySelected: onCategorySelected,
        onSubCategorySelected: onSubCategorySelected,
      ),
    );
  }
}

class _AllCategoriesSheet extends StatefulWidget {
  final List<CategoryModel> categories;
  final String selectedCategoryId;
  final String? selectedSubCategoryId;
  final String lang;
  final Function(String categoryId) onCategorySelected;
  final Function(String? subCategoryId) onSubCategorySelected;

  const _AllCategoriesSheet({
    required this.categories,
    required this.selectedCategoryId,
    required this.selectedSubCategoryId,
    required this.lang,
    required this.onCategorySelected,
    required this.onSubCategorySelected,
  });

  @override
  State<_AllCategoriesSheet> createState() => _AllCategoriesSheetState();
}

class _AllCategoriesSheetState extends State<_AllCategoriesSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  CategoryModel? _drillCategory;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _searchHint() {
    if (widget.lang == 'Қазақша') return 'Санат іздеу...';
    if (widget.lang == 'Уйғурчә') return 'Санат издәш...';
    return 'Поиск категории...';
  }

  String _allInSectionLabel(String catName) {
    if (widget.lang == 'Қазақша') return 'Барлығы: «$catName»';
    if (widget.lang == 'Уйғурчә') return 'Һәммәси: «$catName»';
    return 'Все в разделе «$catName»';
  }

  String _nothingFoundLabel() {
    return TranslationService.t('nothing_found', widget.lang);
  }

  bool _matchesCategory(CategoryModel cat, String q) {
    return cat.ru.toLowerCase().contains(q) ||
        cat.kz.toLowerCase().contains(q) ||
        cat.ug.toLowerCase().contains(q);
  }

  bool _matchesSub(SubCategoryModel sub, String q) {
    return sub.ru.toLowerCase().contains(q) ||
        sub.kz.toLowerCase().contains(q) ||
        sub.ug.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sheetHeight = MediaQuery.of(context).size.height * 0.75;
    final q = _query.trim().toLowerCase();

    return Container(
      height: sheetHeight,
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset > 0 ? 12 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (_drillCategory != null && q.isEmpty)
                IconButton(
                  onPressed: () => setState(() => _drillCategory = null),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Color(0xFF0F172A)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                ),
              Expanded(
                child: Text(
                  _drillCategory != null && q.isEmpty
                      ? CategoryData.getCategoryName(_drillCategory!, widget.lang)
                      : TranslationService.t('category_label', widget.lang),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Color(0xFF667085)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: _searchHint(),
              hintStyle: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF94A3B8)),
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF667085)),
              suffixIcon: q.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18, color: Color(0xFF94A3B8)),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFF2864E8)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: q.isNotEmpty
                ? _buildSearchResults(q)
                : (_drillCategory != null ? _buildSubCategoryList(_drillCategory!) : _buildCategoryGrid()),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(String q) {
    final List<({CategoryModel cat, SubCategoryModel? sub})> matches = [];
    for (final cat in widget.categories) {
      if (_matchesCategory(cat, q)) {
        matches.add((cat: cat, sub: null));
      }
      final subs = cat.subCategories;
      if (subs != null) {
        for (final sub in subs) {
          if (_matchesSub(sub, q)) {
            matches.add((cat: cat, sub: sub));
          }
        }
      }
    }

    if (matches.isEmpty) {
      return Center(
        child: Text(
          _nothingFoundLabel(),
          style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF94A3B8), fontWeight: FontWeight.w600),
        ),
      );
    }

    return ListView.separated(
      itemCount: matches.length,
      separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
      itemBuilder: (context, index) {
        final item = matches[index];
        final catName = CategoryData.getCategoryName(item.cat, widget.lang);
        final subName = item.sub != null ? CategoryData.getSubCategoryName(item.sub!, widget.lang) : null;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          leading: Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFF5F7FA),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Category3dIcon(
              categoryId: item.cat.id,
              fallbackIcon: item.cat.icon,
              size: 28,
            ),
          ),
          title: Text(
            subName != null ? '$catName → $subName' : catName,
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF0F172A)),
          ),
          trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          onTap: () {
            widget.onCategorySelected(item.cat.id);
            if (item.sub != null) {
              widget.onSubCategorySelected(item.sub!.id);
            }
            Navigator.pop(context);
          },
        );
      },
    );
  }

  Widget _buildCategoryGrid() {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.95,
      ),
      itemCount: widget.categories.length,
      itemBuilder: (context, index) {
        final cat = widget.categories[index];
        final isSelected = widget.selectedCategoryId == cat.id;
        final hasSubs = cat.subCategories != null && cat.subCategories!.isNotEmpty;
        return GestureDetector(
          onTap: () {
            if (hasSubs) {
              setState(() => _drillCategory = cat);
            } else {
              widget.onCategorySelected(cat.id);
              Navigator.pop(context);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFEEF4FF) : const Color(0xFFF5F7FA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFEDF1F7),
                width: isSelected ? 1.8 : 1.0,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Category3dIcon(
                  categoryId: cat.id,
                  fallbackIcon: cat.icon,
                  size: 38,
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: Text(
                    CategoryData.getCategoryName(cat, widget.lang),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      height: 1.15,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF172033),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSubCategoryList(CategoryModel cat) {
    final subs = cat.subCategories ?? const <SubCategoryModel>[];
    final catName = CategoryData.getCategoryName(cat, widget.lang);
    return ListView.separated(
      itemCount: subs.length + 1,
      separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
      itemBuilder: (context, index) {
        if (index == 0) {
          final isAllSelected = widget.selectedCategoryId == cat.id && widget.selectedSubCategoryId == null;
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 6),
            title: Text(
              _allInSectionLabel(catName),
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF2864E8),
              ),
            ),
            trailing: isAllSelected
                ? const Icon(Icons.check_circle_rounded, color: Color(0xFF2864E8), size: 20)
                : const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
            onTap: () {
              widget.onCategorySelected(cat.id);
              Navigator.pop(context);
            },
          );
        }
        final sub = subs[index - 1];
        final isSubSelected = widget.selectedCategoryId == cat.id && widget.selectedSubCategoryId == sub.id;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
          title: Text(
            CategoryData.getSubCategoryName(sub, widget.lang),
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: isSubSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSubSelected ? const Color(0xFF2864E8) : const Color(0xFF0F172A),
            ),
          ),
          trailing: isSubSelected
              ? const Icon(Icons.check_circle_rounded, color: Color(0xFF2864E8), size: 20)
              : const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          onTap: () {
            widget.onCategorySelected(cat.id);
            widget.onSubCategorySelected(sub.id);
            Navigator.pop(context);
          },
        );
      },
    );
  }
}
