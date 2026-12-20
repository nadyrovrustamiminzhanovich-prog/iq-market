import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_global_search_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:provider/provider.dart';

/// Блок «Полезное рядом» на Главном экране (компактные пастельные плитки
/// с горизонтальной прокруткой, поиском по организациям и кнопкой «›»):
/// Кафе и еда • Медицина • Автоуслуги • Мастера • Базы отдыха • Справочник.
class UsefulNearbyHome extends StatelessWidget {
  final ValueChanged<DirectorySection> onSectionTap;
  final VoidCallback onAddTap;
  final VoidCallback? onSearchTap;
  final bool embedded;

  const UsefulNearbyHome({
    super.key,
    required this.onSectionTap,
    required this.onAddTap,
    this.onSearchTap,
    this.embedded = false,
  });

  static const List<DirectorySection> _primarySections = [
    DirectorySection.cafe,
    DirectorySection.medicine,
    DirectorySection.autoServices,
    DirectorySection.masters,
    DirectorySection.hotSprings,
    DirectorySection.emergency,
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

  void _openAllSectionsSheet(BuildContext context, String lang) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          TranslationService.t('useful_nearby', lang),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.subtextLight,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: AppColors.bgLight,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _openGlobalSearch(context);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              PhosphorIconsRegular.magnifyingGlass,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                TranslationService.t(
                                  'dir_search_all_hint',
                                  lang,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w400,
                                  color: AppColors.subtextLight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (int i = 0; i < DirectorySection.values.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _AllSectionSheetTile(
                      section: DirectorySection.values[i],
                      lang: lang,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        onSectionTap(DirectorySection.values[i]);
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        AppHaptics.light();
                        onAddTap();
                      },
                      icon: const Icon(
                        Icons.add_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      label: Text(
                        TranslationService.t('dir_add_btn', lang),
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.primaryLight,
                        side: const BorderSide(color: AppColors.primaryBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<AppConfigProvider>(context).language;
    final isCompact = MediaQuery.sizeOf(context).width < 360;
    final double gap = isCompact ? 6 : 9;

    return Padding(
      padding: embedded
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      AppHaptics.light();
                      _openAllSectionsSheet(context, lang);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              PhosphorIconsRegular.squaresFour,
                              size: 15,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                TranslationService.t('useful_nearby', lang),
                                maxLines: 1,
                                style: GoogleFonts.inter(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openGlobalSearch(context),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 8 : 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.primaryBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          PhosphorIconsRegular.magnifyingGlass,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          TranslationService.t('dir_search_all_btn', lang),
                          maxLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final double tileWidth =
                        (constraints.maxWidth - gap * 3) / 4;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          for (int i = 0; i < _primarySections.length; i++) ...[
                            if (i > 0) SizedBox(width: gap),
                            SizedBox(
                              width: tileWidth,
                              child: _DirectoryCompactTile(
                                section: _primarySections[i],
                                lang: lang,
                                isCompact: isCompact,
                                onTap: () => onSectionTap(_primarySections[i]),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Tooltip(
                    message: TranslationService.t('useful_nearby', lang),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.primaryBorder,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.textDark
                                .withValues(alpha: 0.08),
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
                          onTap: () {
                            AppHaptics.light();
                            _openAllSectionsSheet(context, lang);
                          },
                          child: const Icon(
                            Icons.chevron_right_rounded,
                            size: 17,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AllSectionSheetTile extends StatelessWidget {
  final DirectorySection section;
  final String lang;
  final VoidCallback onTap;

  const _AllSectionSheetTile({
    required this.section,
    required this.lang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tileGradient = _tileGradientFor(section);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: tileGradient,
        ),
        border: Border.all(
          color: section.borderColor.withValues(alpha: 0.55),
          width: 0.9,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            AppHaptics.light();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Center(
                    child: DirectorySectionIcon(
                      section: section,
                      size: 21,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        section.flatTitle(lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        section.subtitle(lang),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: AppColors.subtextLight,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: section.accentColor,
                ),
              ],
            ),
          ),
        ),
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
  }
}

class _DirectoryCompactTile extends StatelessWidget {
  final DirectorySection section;
  final String lang;
  final bool isCompact;
  final VoidCallback onTap;

  const _DirectoryCompactTile({
    required this.section,
    required this.lang,
    required this.isCompact,
    required this.onTap,
  });

  List<Color> get _tileGradient => _tileGradientFor(section);

  @override
  Widget build(BuildContext context) {
    final title = section.homeTitle(lang);
    final isSingleLineTitle = !title.contains('\n');
    final double iconSize = isCompact ? 24 : 26;

    return Container(
      constraints: const BoxConstraints(minHeight: 74),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _tileGradient,
        ),
        border: Border.all(
          color: section.borderColor.withValues(alpha: 0.45),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: section.accentColor.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            AppHaptics.light();
            onTap();
          },
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 3 : 5,
              vertical: 7,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                DirectorySectionIcon(
                  section: section,
                  size: iconSize,
                ),
                const SizedBox(height: 4),
                if (isSingleLineTitle)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: isCompact ? 11 : 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark,
                        height: 1.15,
                      ),
                    ),
                  )
                else
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: isCompact ? 11 : 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                      height: 1.15,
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
