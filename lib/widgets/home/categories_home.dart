import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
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

  const CategoriesHome({
    super.key,
    required this.onCategorySelected,
    required this.onTaxiTap,
    this.selectedCategoryId = 'Все',
    this.embedded = false,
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

  String _getCatName(CategoryModel cat, String lang) {
    if (lang == 'Уйғурчә') return cat.ug.isNotEmpty ? cat.ug : cat.ru;
    if (lang == 'Қазақша') return cat.kz.isNotEmpty ? cat.kz : cat.ru;
    return cat.ru;
  }

  @override
  Widget build(BuildContext context) {
    final config = Provider.of<AppConfigProvider>(context);
    final lang = config.language;

    // Локализация подписей (короткие названия во избежание переполнения)
    String transportName = 'Авто';
    String malBazarName = 'МалБазар';
    String electroName = 'Техника';
    String reName = 'Жилье';
    String allCatsName = 'Категории';

    if (lang == 'Қазақша') {
      transportName = 'Авто';
      malBazarName = 'Малбазар';
      electroName = 'Техника';
      reName = 'Мүлік';
      allCatsName = 'Санаттар';
    } else if (lang == 'Уйғурчә') {
      transportName = 'Авто';
      malBazarName = 'Малбазар';
      electroName = 'Техника';
      reName = 'Мүлүк';
      allCatsName = 'Санатлар';
    }

    final bool isTransportSelected = selectedCategoryId == 'Авто';
    final bool isMalBazarSelected = selectedCategoryId == 'Малбазар';
    final bool isElectroSelected = selectedCategoryId == 'Электроника';
    final bool isReSelected = selectedCategoryId == 'Недвижимость';

    // "Все категории" считается выбранной, если активен любой другой фильтр, кроме этих четырех
    final bool isAllCatsSelected = selectedCategoryId != 'Все' &&
        !['Авто', 'Малбазар', 'Электроника', 'Недвижимость']
            .contains(selectedCategoryId);

    return Container(
      margin: embedded
          ? EdgeInsets.zero
          : const EdgeInsets.only(top: 8, bottom: 0),
      padding:
          embedded ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _rowCatItem(
            context,
            transportName,
            PhosphorIconsRegular.car,
            _autoPalette,
            () => onCategorySelected('Авто'),
            isSelected: isTransportSelected,
          ),
          const SizedBox(width: 5),
          _rowCatItem(
            context,
            malBazarName,
            PhosphorIconsRegular.basket,
            _malPalette,
            () => onCategorySelected('Малбазар'),
            isSelected: isMalBazarSelected,
          ),
          const SizedBox(width: 5),
          _rowCatItem(
            context,
            electroName,
            PhosphorIconsRegular.deviceMobile,
            _electroPalette,
            () => onCategorySelected('Электроника'),
            isSelected: isElectroSelected,
          ),
          const SizedBox(width: 5),
          _rowCatItem(
            context,
            reName,
            PhosphorIconsRegular.house,
            _rePalette,
            () => onCategorySelected('Недвижимость'),
            isSelected: isReSelected,
          ),
          const SizedBox(width: 5),
          _rowCatItem(
            context,
            allCatsName,
            PhosphorIconsRegular.squaresFour,
            _allPalette,
            () => _showAllCategoriesSheet(context, lang),
            isSelected: isAllCatsSelected,
          ),
        ],
      ),
    );
  }

  Widget _rowCatItem(
    BuildContext context,
    String name,
    IconData icon,
    _CatPalette palette,
    VoidCallback onTap, {
    bool isSelected = false,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 72,
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? palette.accent : null,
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
                      color: palette.accent.withValues(alpha: 0.25),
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
                color: isSelected ? Colors.white : palette.accent,
                size: 23,
              ),
              const SizedBox(height: 6),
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
      ),
    );
  }

  Widget _sheetCatItem(
    BuildContext context,
    String name,
    IconData icon,
    _CatPalette palette,
    VoidCallback onTap, {
    bool isSelected = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isSelected ? palette.accent : null,
              gradient: isSelected
                  ? null
                  : LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: palette.gradient,
                    ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: palette.accent.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              icon,
              color: isSelected ? Colors.white : palette.accent,
              size: 26,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Center(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    height: 1.15,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? palette.accent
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

  void _showAllCategoriesSheet(BuildContext context, String lang) {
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
                  child: Text(
                    TranslationService.t('all_categories_title', lang),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF172033),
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
                  childAspectRatio: 0.72,
                ),
                itemCount: CategoryData.categories.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _sheetCatItem(
                      context,
                      TranslationService.t('all', lang),
                      Icons.grid_view_rounded,
                      _allPalette,
                      () {
                        onCategorySelected('Все');
                        Navigator.pop(context);
                      },
                      isSelected: selectedCategoryId == 'Все',
                    );
                  }
                  final cat = CategoryData.categories[index - 1];
                  final palette =
                      _sheetPalettes[(index - 1) % _sheetPalettes.length];
                  return _sheetCatItem(
                    context,
                    _getCatName(cat, lang),
                    cat.icon,
                    palette,
                    () {
                      onCategorySelected(cat.id);
                      Navigator.pop(context);
                    },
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
}
