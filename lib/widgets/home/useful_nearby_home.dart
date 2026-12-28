import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_global_search_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/useful_nearby_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:provider/provider.dart';

/// Блок «Полезное рядом» на Главном экране — сетка 3×2 из пастельных плиток:
/// Кафе и еда • Медицина • Автоуслуги
/// Мастера • Справочник • Базы отдыха.
class UsefulNearbyHome extends StatelessWidget {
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

  static const List<DirectorySection> _row1 = [
    DirectorySection.cafe,
    DirectorySection.medicine,
    DirectorySection.autoServices,
  ];

  static const List<DirectorySection> _row2 = [
    DirectorySection.masters,
    DirectorySection.emergency,
    DirectorySection.hotSprings,
  ];

  void _openGlobalSearch(BuildContext context) {
    AppHaptics.light();
    if (onSearchTap != null) {
      onSearchTap!();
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
          onSectionTap: onSectionTap,
          onAddTap: onAddTap,
          onSearchTap: () => _openGlobalSearch(context),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<AppConfigProvider>(context).language;
    final isCompact = MediaQuery.sizeOf(context).width < 360;
    final double gap = isCompact ? 8 : 10;

    return Padding(
      padding: embedded
          ? EdgeInsets.zero
          : EdgeInsets.fromLTRB(16, showHeader ? 10 : 2, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showHeader) ...[
            Row(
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
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              for (int i = 0; i < _row1.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Expanded(
                  child: _DirectoryGridTile(
                    section: _row1[i],
                    lang: lang,
                    isCompact: isCompact,
                    monochromeBlue: monochromeBlue,
                    singleLineTitles: singleLineTitles,
                    onTap: () => onSectionTap(_row1[i]),
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: gap),
          Row(
            children: [
              for (int i = 0; i < _row2.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Expanded(
                  child: _DirectoryGridTile(
                    section: _row2[i],
                    lang: lang,
                    isCompact: isCompact,
                    monochromeBlue: monochromeBlue,
                    singleLineTitles: singleLineTitles,
                    onTap: () => onSectionTap(_row2[i]),
                  ),
                ),
              ],
            ],
          ),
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
  }
}

class _DirectoryGridTile extends StatelessWidget {
  final DirectorySection section;
  final String lang;
  final bool isCompact;
  final bool monochromeBlue;
  final bool singleLineTitles;
  final VoidCallback onTap;

  const _DirectoryGridTile({
    required this.section,
    required this.lang,
    required this.isCompact,
    required this.monochromeBlue,
    required this.singleLineTitles,
    required this.onTap,
  });

  bool get _isTwoLine =>
      !singleLineTitles &&
      (section == DirectorySection.cafe ||
          section == DirectorySection.hotSprings);

  @override
  Widget build(BuildContext context) {
    final String label =
        _isTwoLine ? section.homeTitle(lang) : section.flatTitle(lang);
    final double iconSize =
        monochromeBlue ? (isCompact ? 48 : 56) : (isCompact ? 27 : 31);
    final double tileHeight =
        monochromeBlue ? (isCompact ? 88 : 94) : (isCompact ? 84 : 92);

    return Container(
      height: tileHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(monochromeBlue ? 16 : 18),
        gradient: monochromeBlue
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFFFFF), Color(0xFFF3F7FE)],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _tileGradientFor(section),
              ),
        border: Border.all(
          color: monochromeBlue
              ? const Color(0xFFE5EDF9)
              : section.borderColor.withValues(alpha: 0.25),
          width: monochromeBlue ? 1 : 0.8,
        ),
        boxShadow: monochromeBlue
            ? [
                BoxShadow(
                  color: const Color(0xFF172033).withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(monochromeBlue ? 16 : 18),
        child: InkWell(
          borderRadius: BorderRadius.circular(monochromeBlue ? 16 : 18),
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
                const SizedBox(height: 6),
                if (_isTwoLine)
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: isCompact ? 12 : 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                          height: 1.15,
                        ),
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
