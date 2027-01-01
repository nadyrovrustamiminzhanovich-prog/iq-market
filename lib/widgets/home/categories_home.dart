import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/widgets/category_3d_icon.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

class _CatPalette {
  final List<Color> gradient;
  final Color accent;
  const _CatPalette(this.gradient, this.accent);
}

class CategoriesHome extends StatelessWidget {
  final Function(String) onCategorySelected;
  final VoidCallback onTaxiTap;
  final String selectedCategoryId;
  final bool embedded;
  final bool monochromeBlue;

  const CategoriesHome({
    super.key,
    required this.onCategorySelected,
    required this.onTaxiTap,
    this.selectedCategoryId = 'Все',
    this.embedded = false,
    this.monochromeBlue = false,
  });

  static const _autoPalette =
      _CatPalette([Color(0xFFEEF2FF), Color(0xFFE0E7FF)], Color(0xFF4F46E5));
  static const _malPalette =
      _CatPalette([Color(0xFFECFDF5), Color(0xFFD1FAE5)], Color(0xFF059669));
  static const _electroPalette =
      _CatPalette([Color(0xFFECFEFF), Color(0xFFCFFAFE)], Color(0xFF0284C7));
  static const _rePalette =
      _CatPalette([Color(0xFFFFF7ED), Color(0xFFFFEDD5)], Color(0xFFEA580C));
  static const _allPalette =
      _CatPalette([Color(0xFFFAF5FF), Color(0xFFF3E8FF)], Color(0xFF9333EA));

  static const List<_CatPalette> _sheetPalettes = [
    _autoPalette,
    _malPalette,
    _electroPalette,
    _rePalette,
    _allPalette,
    _CatPalette([Color(0xFFFDF2F8), Color(0xFFFCE7F3)], Color(0xFFDB2777)),
  ];

  static const List<String> _featuredOrder = [
    'Авто',
    'Малбазар',
    'Электроника',
    'Недвижимость',
  ];

  static String _getCatNameStatic(CategoryModel cat, String lang) {
    if (lang == 'Уйғурчә') return cat.ug.isNotEmpty ? cat.ug : cat.ru;
    if (lang == 'Қазақша') return cat.kz.isNotEmpty ? cat.kz : cat.ru;
    return cat.ru;
  }

  static String _shortDisplayName(CategoryModel cat, String lang) {
    if (cat.id == 'Авто') return 'Авто';
    if (cat.id == 'Малбазар') {
      return lang == 'Русский' ? 'МалБазар' : 'Малбазар';
    }
    if (cat.id == 'Электроника') return 'Техника';
    if (cat.id == 'Недвижимость') {
      if (lang == 'Қазақша') return 'Мүлік';
      if (lang == 'Уйғурчә') return 'Мүлүк';
      return 'Жилье';
    }
    return _getCatNameStatic(cat, lang);
  }

  List<CategoryModel> _orderedCategories() {
    final ordered = <CategoryModel>[];
    for (final id in _featuredOrder) {
      final found = CategoryData.findCategory(id);
      if (found != null) ordered.add(found);
    }
    for (final cat in CategoryData.categories) {
      if (!_featuredOrder.contains(cat.id)) {
        ordered.add(cat);
      }
    }
    return ordered;
  }

  static void showAllCategoriesSheet(
    BuildContext context,
    String lang, {
    required String selectedCategoryId,
    required Function(String) onCategorySelected,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.78,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      TranslationService.t('all_categories_title', lang),
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF172033),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF667085),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 115,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.66,
                ),
                itemCount: CategoryData.categories.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _buildStaticSheetCatItem(
                      TranslationService.t('all', lang),
                      Icons.grid_view_rounded,
                      () {
                        onCategorySelected('Все');
                        Navigator.pop(context);
                      },
                      categoryId: 'Все',
                      isSelected: selectedCategoryId == 'Все',
                    );
                  }
                  final cat = CategoryData.categories[index - 1];
                  return _buildStaticSheetCatItem(
                    _getCatNameStatic(cat, lang),
                    cat.icon,
                    () {
                      onCategorySelected(cat.id);
                      Navigator.pop(context);
                    },
                    categoryId: cat.id,
                    isSelected: selectedCategoryId == cat.id,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildStaticSheetCatItem(
    String name,
    IconData icon,
    VoidCallback onTap, {
    required String categoryId,
    bool isSelected = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFFEBF2FF)
                  : const Color(0xFFF1F5FD),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFF2563EB)
                    : const Color(0xFFE4ECF8),
                width: isSelected ? 1.8 : 1,
              ),
            ),
            child: Category3dIcon(
              categoryId: categoryId,
              fallbackIcon: icon,
              size: 48,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Center(
                child: (!name.contains(' ') && !name.contains('/'))
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          name,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            height: 1.15,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? const Color(0xFF2563EB)
                                : const Color(0xFF172033),
                          ),
                        ),
                      )
                    : Text(
                        name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        softWrap: true,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          height: 1.15,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? const Color(0xFF2563EB)
                              : const Color(0xFF172033),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = Provider.of<AppConfigProvider>(context);
    final lang = config.language;
    final orderedCats = _orderedCategories();
    final bool isCompact = MediaQuery.sizeOf(context).width < 360;
    final double gap = isCompact ? 7 : 9;
    final double tileWidth = isCompact ? 84 : 92;
    final double allTileWidth = isCompact ? 90 : 98;
    final bool isAllCatsSelected = selectedCategoryId != 'Все' &&
        !_featuredOrder.contains(selectedCategoryId);

    return Container(
      margin: embedded
          ? EdgeInsets.zero
          : const EdgeInsets.only(top: 4, bottom: 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: embedded
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < orderedCats.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              _carouselCatItem(
                context,
                _shortDisplayName(orderedCats[i], lang),
                orderedCats[i].icon,
                _sheetPalettes[i % _sheetPalettes.length],
                () => onCategorySelected(orderedCats[i].id),
                categoryId: orderedCats[i].id,
                width: tileWidth,
                isSelected: selectedCategoryId == orderedCats[i].id,
              ),
            ],
            SizedBox(width: gap),
            _allCategoriesEndTile(
              context,
              TranslationService.t('all_categories_title', lang),
              width: allTileWidth,
              isSelected: isAllCatsSelected,
              onTap: () => showAllCategoriesSheet(
                context,
                lang,
                selectedCategoryId: selectedCategoryId,
                onCategorySelected: onCategorySelected,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _carouselCatItem(
    BuildContext context,
    String name,
    IconData icon,
    _CatPalette palette,
    VoidCallback onTap, {
    required String categoryId,
    required double width,
    bool isSelected = false,
  }) {
    final bool isMultiWord = name.contains(' ') || name.contains('/');
    if (monochromeBlue) {
      final bool isCompact = MediaQuery.sizeOf(context).width < 360;
      final double tileHeight = isCompact ? 88 : 94;
      final double iconSize = isMultiWord
          ? (isCompact ? 40 : 44)
          : (isCompact ? 46 : 54);
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: width,
          height: tileHeight,
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 3 : 5,
            vertical: isCompact ? 5 : 6,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFFEBF2FF)
                : const Color(0xFFF1F5FD),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF2563EB)
                  : const Color(0xFFE4ECF8),
              width: isSelected ? 1.8 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Category3dIcon(
                categoryId: categoryId,
                fallbackIcon: icon,
                size: iconSize,
              ),
              SizedBox(height: isMultiWord ? 4 : 6),
              if (isMultiWord)
                Flexible(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    softWrap: true,
                    style: GoogleFonts.inter(
                      fontSize: isCompact ? 10.5 : 11,
                      height: 1.12,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected
                          ? const Color(0xFF2563EB)
                          : const Color(0xFF172033),
                    ),
                  ),
                )
              else
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      height: 1.15,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected
                          ? const Color(0xFF2563EB)
                          : const Color(0xFF172033),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final Color activeBg = palette.accent;
    final Color iconColor = isSelected ? Colors.white : palette.accent;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: width,
        height: 72,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : null,
          gradient: isSelected
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: palette.gradient,
                ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeBg.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: iconColor,
              size: isMultiWord ? 20 : 23,
            ),
            SizedBox(height: isMultiWord ? 4 : 6),
            if (isMultiWord)
              Flexible(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  softWrap: true,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    height: 1.12,
                    fontWeight: FontWeight.w600,
                    color:
                        isSelected ? Colors.white : const Color(0xFF172033),
                  ),
                ),
              )
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color:
                        isSelected ? Colors.white : const Color(0xFF172033),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _allCategoriesEndTile(
    BuildContext context,
    String label, {
    required double width,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final bool isCompact = MediaQuery.sizeOf(context).width < 360;
    final double tileHeight =
        monochromeBlue ? (isCompact ? 88 : 94) : 72;
    final double iconSize =
        monochromeBlue ? (isCompact ? 38 : 42) : 20;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: width,
        height: tileHeight,
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 4 : 6,
          vertical: isCompact ? 5 : 6,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF2FF), Color(0xFFDCEAFF)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF2563EB)
                : const Color(0xFFBBD4FD),
            width: isSelected ? 1.8 : 1.2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Category3dIcon(
              categoryId: 'Категории',
              fallbackIcon: PhosphorIconsRegular.squaresFour,
              size: iconSize,
            ),
            const SizedBox(height: 4),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                softWrap: true,
                style: GoogleFonts.inter(
                  fontSize: isCompact ? 10.5 : 11,
                  height: 1.12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1D5EEB),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
