import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_global_search_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/useful_nearby_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/widgets/category_3d_icon.dart';
import 'package:provider/provider.dart';

/// Блок «Полезное рядом» на Главном экране — постраничная сетка 3×2 (PageView)
/// с яркими 3D-иконками, светлыми карточками, точками-индикаторами страниц
/// и плиткой «Все категории» в конце.
class UsefulNearbyHome extends StatefulWidget {
  final ValueChanged<DirectorySection> onSectionTap;
  final VoidCallback onAddTap;
  final VoidCallback? onSearchTap;
  final bool embedded;
  final bool showHeader;
  final bool monochromeBlue;
  final bool singleLineTitles;

  const UsefulNearbyHome({
    super.key,
    required this.onSectionTap,
    required this.onAddTap,
    this.onSearchTap,
    this.embedded = false,
    this.showHeader = true,
    this.monochromeBlue = false,
    this.singleLineTitles = false,
  });

  @override
  State<UsefulNearbyHome> createState() => _UsefulNearbyHomeState();
}

class _UsefulNearbyHomeState extends State<UsefulNearbyHome> {
  static const int _pageSize = 6;

  static const List<DirectorySection> _orderedSections = [
    DirectorySection.cafe,
    DirectorySection.medicine,
    DirectorySection.autoServices,
    DirectorySection.masters,
    DirectorySection.emergency,
    DirectorySection.hotSprings,
    DirectorySection.hotels,
    DirectorySection.flowers,
  ];

  late final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<List<DirectorySection?>> _buildPages() {
    // null означает плитку «Все категории» в конце списка
    final items = <DirectorySection?>[..._orderedSections, null];
    final pages = <List<DirectorySection?>>[];
    for (int i = 0; i < items.length; i += _pageSize) {
      final chunk = items.sublist(
        i,
        (i + _pageSize) > items.length ? items.length : i + _pageSize,
      );
      pages.add(chunk);
    }
    return pages;
  }

  void _openGlobalSearch(BuildContext context) {
    AppHaptics.light();
    if (widget.onSearchTap != null) {
      widget.onSearchTap!();
      return;
    }
    final city = Provider.of<AppConfigProvider>(context, listen: false).city;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DirectoryGlobalSearchScreen(initialCity: city),
      ),
    );
  }

  void _openAllSectionsScreen(BuildContext context) {
    AppHaptics.light();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UsefulNearbyScreen(
          onSectionTap: widget.onSectionTap,
          onAddTap: widget.onAddTap,
          onSearchTap: () => _openGlobalSearch(context),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<AppConfigProvider>(context).language;
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final bool isCompact = screenWidth < 360;
    final double gap = isCompact ? 8 : 10;
    final double tileHeight = widget.monochromeBlue
        ? (isCompact ? 92 : 102)
        : (isCompact ? 86 : 94);
    final double gridHeight = tileHeight * 2 + gap;
    final pages = _buildPages();

    return Padding(
      padding: widget.embedded
          ? EdgeInsets.zero
          : EdgeInsets.only(top: widget.showHeader ? 10 : 2, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showHeader) ...[
            Padding(
              padding: widget.embedded
                  ? EdgeInsets.zero
                  : const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openAllSectionsScreen(context),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          TranslationService.t('useful_nearby', lang),
                          maxLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openAllSectionsScreen(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              TranslationService.t('all', lang),
                              maxLines: 1,
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: gridHeight,
            child: PageView.builder(
              controller: _pageController,
              physics: const BouncingScrollPhysics(),
              itemCount: pages.length,
              onPageChanged: (index) {
                if (_currentPage != index) {
                  setState(() => _currentPage = index);
                }
              },
              itemBuilder: (context, pageIndex) {
                final pageItems = pages[pageIndex];
                final row1 = <Widget>[];
                final row2 = <Widget>[];
                for (int slot = 0; slot < _pageSize; slot++) {
                  final Widget cell = slot < pageItems.length
                      ? (pageItems[slot] != null
                          ? _DirectoryGridTile(
                              section: pageItems[slot]!,
                              lang: lang,
                              isCompact: isCompact,
                              monochromeBlue: widget.monochromeBlue,
                              singleLineTitles: widget.singleLineTitles,
                              tileHeight: tileHeight,
                              onTap: () =>
                                  widget.onSectionTap(pageItems[slot]!),
                            )
                          : _AllCategoriesTile(
                              lang: lang,
                              isCompact: isCompact,
                              monochromeBlue: widget.monochromeBlue,
                              tileHeight: tileHeight,
                              onTap: () => _openAllSectionsScreen(context),
                            ))
                      : const SizedBox.shrink();
                  if (slot < 3) {
                    if (slot > 0) row1.add(SizedBox(width: gap));
                    row1.add(Expanded(child: cell));
                  } else {
                    if (slot > 3) row2.add(SizedBox(width: gap));
                    row2.add(Expanded(child: cell));
                  }
                }
                return Padding(
                  padding: widget.embedded
                      ? EdgeInsets.zero
                      : const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(children: row1),
                      SizedBox(height: gap),
                      Row(children: row2),
                    ],
                  ),
                );
              },
            ),
          ),
          if (pages.length > 1) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (int i = 0; i < pages.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      AppHaptics.selection();
                      _pageController.animateToPage(
                        i,
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                      );
                    },
                    child: AnimatedContainer(
                      key: ValueKey('useful_nearby_dot_$i'),
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      width: _currentPage == i ? 20 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _currentPage == i
                            ? const Color(0xFF2563EB)
                            : const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

List<Color> _tileGradientFor(DirectorySection section) {
  switch (section) {
    case DirectorySection.cafe:
      return const [Color(0xFFFFF6EB), Color(0xFFFDEBD6)];
    case DirectorySection.medicine:
      return const [Color(0xFFEBF9F4), Color(0xFFD5F2E8)];
    case DirectorySection.autoServices:
      return const [Color(0xFFF1F1FC), Color(0xFFE3E2FA)];
    case DirectorySection.masters:
      return const [Color(0xFFEEF6FD), Color(0xFFDAEBFB)];
    case DirectorySection.emergency:
      return const [Color(0xFFFDF0F3), Color(0xFFFADCE3)];
    case DirectorySection.hotSprings:
      return const [Color(0xFFEBFAFB), Color(0xFFD3F2F5)];
    case DirectorySection.hotels:
      return const [Color(0xFFF3F0FF), Color(0xFFE4DEFC)];
    case DirectorySection.flowers:
      return const [Color(0xFFFFF0F6), Color(0xFFFCDCE9)];
  }
}

class _DirectoryGridTile extends StatelessWidget {
  final DirectorySection section;
  final String lang;
  final bool isCompact;
  final bool monochromeBlue;
  final bool singleLineTitles;
  final double tileHeight;
  final VoidCallback onTap;

  const _DirectoryGridTile({
    required this.section,
    required this.lang,
    required this.isCompact,
    required this.monochromeBlue,
    required this.singleLineTitles,
    required this.tileHeight,
    required this.onTap,
  });

  bool get _isTwoLine =>
      !singleLineTitles && section == DirectorySection.hotSprings;

  @override
  Widget build(BuildContext context) {
    final String label =
        _isTwoLine ? section.homeTitle(lang) : section.flatTitle(lang);
    final bool isMultiWord = label.contains(' ') || label.contains('\n');
    final double iconSize = isMultiWord
        ? (monochromeBlue ? (isCompact ? 42 : 48) : (isCompact ? 26 : 30))
        : (monochromeBlue ? (isCompact ? 50 : 58) : (isCompact ? 29 : 33));

    return Container(
      height: tileHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: monochromeBlue
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFFFFF), Color(0xFFF6F8FC)],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _tileGradientFor(section),
              ),
        border: Border.all(
          color: monochromeBlue
              ? const Color(0xFFE2E8F0)
              : section.borderColor.withValues(alpha: 0.25),
          width: monochromeBlue ? 1 : 0.8,
        ),
        boxShadow: monochromeBlue
            ? [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            AppHaptics.light();
            onTap();
          },
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 4 : 6,
              vertical: isCompact ? 5 : 6,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                DirectorySectionIcon(
                  section: section,
                  size: iconSize,
                  use3d: monochromeBlue ? true : false,
                ),
                SizedBox(height: isMultiWord ? 4 : 6),
                if (isMultiWord)
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      softWrap: true,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: isCompact ? 11 : 11.5,
                        fontWeight: monochromeBlue
                            ? FontWeight.w600
                            : FontWeight.w700,
                        color: AppColors.textDark,
                        height: 1.12,
                      ),
                    ),
                  )
                else
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: isCompact ? 12 : 13,
                        fontWeight: monochromeBlue
                            ? FontWeight.w600
                            : FontWeight.w700,
                        color: AppColors.textDark,
                        height: 1.15,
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

class _AllCategoriesTile extends StatelessWidget {
  final String lang;
  final bool isCompact;
  final bool monochromeBlue;
  final double tileHeight;
  final VoidCallback onTap;

  const _AllCategoriesTile({
    required this.lang,
    required this.isCompact,
    required this.monochromeBlue,
    required this.tileHeight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final double iconSize =
        monochromeBlue ? (isCompact ? 42 : 48) : (isCompact ? 26 : 30);

    return Container(
      height: tileHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF2FF), Color(0xFFDCEAFF)],
        ),
        border: Border.all(
          color: const Color(0xFFBBD4FD),
          width: 1.2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 4 : 6,
              vertical: isCompact ? 5 : 6,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Category3dIcon(
                  categoryId: 'Категории',
                  fallbackIcon: Icons.grid_view_rounded,
                  size: iconSize,
                ),
                const SizedBox(height: 4),
                Flexible(
                  child: Text(
                    TranslationService.t('all_categories_title', lang),
                    maxLines: 2,
                    softWrap: true,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: isCompact ? 11 : 11.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1D5EEB),
                      height: 1.12,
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
