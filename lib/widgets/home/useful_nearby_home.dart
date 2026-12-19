import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:provider/provider.dart';

/// Блок «Полезное рядом» на Главном экране (1×4 компактные пастельные плитки
/// с горизонтальной прокруткой и кнопкой «›» для будущих разделов):
/// Кафе и еда • Медицина • Мастера и СТО • Справочник.
class UsefulNearbyHome extends StatelessWidget {
  final ValueChanged<DirectorySection> onSectionTap;
  final VoidCallback onAddTap;
  final bool embedded;

  const UsefulNearbyHome({
    super.key,
    required this.onSectionTap,
    required this.onAddTap,
    this.embedded = false,
  });

  static const List<DirectorySection> _primarySections = [
    DirectorySection.cafe,
    DirectorySection.medicine,
    DirectorySection.masters,
    DirectorySection.emergency,
  ];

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
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0F172A),
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Color(0xFF64748B),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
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
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.grid_view_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  TranslationService.t('useful_nearby', lang),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: const Color(0xFFEBF3FF),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    AppHaptics.light();
                    onAddTap();
                  },
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                          color: const Color(0xFFDCEBFF),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0F172A)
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
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _HotSpringsBannerCard(
            lang: lang,
            isCompact: isCompact,
            onTap: () => onSectionTap(DirectorySection.hotSprings),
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
    final iconGradient = _iconGradientFor(section);
    final icon = _tileIconFor(section);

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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: section == DirectorySection.medicine
                        ? const _GlossyMedicalCross(size: 24)
                        : _GlossyGradientIcon(
                            icon: icon,
                            size: 24,
                            gradientColors: iconGradient,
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
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        section.subtitle(lang),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF475569),
                          height: 1.2,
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
      return const [Color(0xFFFFF8EE), Color(0xFFFFEED8)];
    case DirectorySection.medicine:
      return const [Color(0xFFEEFCF4), Color(0xFFD9F7E6)];
    case DirectorySection.masters:
      return const [Color(0xFFEFF6FF), Color(0xFFDCEBFF)];
    case DirectorySection.emergency:
      return const [Color(0xFFFFF1F3), Color(0xFFFFE2E7)];
    case DirectorySection.hotSprings:
      return const [Color(0xFFE8FAFC), Color(0xFFD2F3F8)];
  }
}

List<Color> _iconGradientFor(DirectorySection section) {
  switch (section) {
    case DirectorySection.cafe:
      return const [Color(0xFFFFB454), Color(0xFFF97316)];
    case DirectorySection.medicine:
      return const [Color(0xFF4ADE80), Color(0xFF16A34A)];
    case DirectorySection.masters:
      return const [Color(0xFF60A5FA), Color(0xFF2563EB)];
    case DirectorySection.emergency:
      return const [Color(0xFFFB7185), Color(0xFFEF4444)];
    case DirectorySection.hotSprings:
      return const [Color(0xFF22D3EE), Color(0xFF0891B2)];
  }
}

IconData _tileIconFor(DirectorySection section) {
  switch (section) {
    case DirectorySection.cafe:
      return Icons.restaurant_rounded;
    case DirectorySection.medicine:
      return Icons.local_hospital_rounded;
    case DirectorySection.masters:
      return Icons.handyman_rounded;
    case DirectorySection.emergency:
      return Icons.call_rounded;
    case DirectorySection.hotSprings:
      return Icons.hot_tub_rounded;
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
  List<Color> get _iconGradient => _iconGradientFor(section);
  IconData get _tileIcon => _tileIconFor(section);

  @override
  Widget build(BuildContext context) {
    final title = section.homeTitle(lang);
    final isSingleLineTitle = !title.contains('\n');
    final double iconSize = isCompact ? 30 : 34;

    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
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
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            AppHaptics.light();
            onTap();
          },
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 3 : 5,
              vertical: 10,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (section == DirectorySection.medicine)
                  _GlossyMedicalCross(size: iconSize)
                else
                  _GlossyGradientIcon(
                    icon: _tileIcon,
                    size: iconSize,
                    gradientColors: _iconGradient,
                  ),
                const SizedBox(height: 6),
                if (isSingleLineTitle)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: isCompact ? 11 : 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E293B),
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
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E293B),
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

class _GlossyGradientIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final List<Color> gradientColors;

  const _GlossyGradientIcon({
    required this.icon,
    required this.size,
    required this.gradientColors,
  });

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradientColors,
      ).createShader(bounds),
      child: Icon(
        icon,
        size: size,
        color: Colors.white,
      ),
    );
  }
}

class _GlossyMedicalCross extends StatelessWidget {
  final double size;

  const _GlossyMedicalCross({required this.size});

  @override
  Widget build(BuildContext context) {
    final double armThickness = size * 0.38;
    final double radius = armThickness * 0.42;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: armThickness,
            height: size * 0.88,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF4ADE80), Color(0xFF16A34A)],
              ),
              borderRadius: BorderRadius.circular(radius),
            ),
          ),
          Container(
            width: size * 0.88,
            height: armThickness,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF4ADE80), Color(0xFF16A34A)],
              ),
              borderRadius: BorderRadius.circular(radius),
            ),
          ),
          Icon(
            Icons.add_rounded,
            size: size * 0.42,
            color: Colors.white.withValues(alpha: 0.92),
          ),
        ],
      ),
    );
  }
}

class _HotSpringsBannerCard extends StatelessWidget {
  final String lang;
  final bool isCompact;
  final VoidCallback onTap;

  const _HotSpringsBannerCard({
    required this.lang,
    required this.isCompact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE8FAFC), Color(0xFFD2F3F8)],
        ),
        border: Border.all(
          color: const Color(0xFF80DEEA).withValues(alpha: 0.6),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0891B2).withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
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
              horizontal: isCompact ? 10 : 14,
              vertical: 10,
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: _GlossyGradientIcon(
                      icon: Icons.hot_tub_rounded,
                      size: 24,
                      gradientColors: [Color(0xFF22D3EE), Color(0xFF0891B2)],
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        TranslationService.t('dir_hotsprings_title_flat', lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: isCompact ? 12.5 : 13.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        TranslationService.t('dir_hotsprings_sub', lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: isCompact ? 10.5 : 11.5,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Color(0xFF0891B2),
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
