import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:provider/provider.dart';

/// Блок «Полезное рядом» на Главном экране (1×4 компактные пастельные плитки):
/// Кафе и еда • Медицина • Мастера и СТО • Важные номера.
class UsefulNearbyHome extends StatelessWidget {
  final ValueChanged<DirectorySection> onSectionTap;
  final VoidCallback onAddTap;

  const UsefulNearbyHome({
    super.key,
    required this.onSectionTap,
    required this.onAddTap,
  });

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<AppConfigProvider>(context).language;
    final isCompact = MediaQuery.sizeOf(context).width < 360;
    final double gap = isCompact ? 6 : 9;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          Row(
            children: [
              Expanded(
                child: _DirectoryCompactTile(
                  section: DirectorySection.cafe,
                  lang: lang,
                  isCompact: isCompact,
                  onTap: () => onSectionTap(DirectorySection.cafe),
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: _DirectoryCompactTile(
                  section: DirectorySection.medicine,
                  lang: lang,
                  isCompact: isCompact,
                  onTap: () => onSectionTap(DirectorySection.medicine),
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: _DirectoryCompactTile(
                  section: DirectorySection.masters,
                  lang: lang,
                  isCompact: isCompact,
                  onTap: () => onSectionTap(DirectorySection.masters),
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: _DirectoryCompactTile(
                  section: DirectorySection.emergency,
                  lang: lang,
                  isCompact: isCompact,
                  onTap: () => onSectionTap(DirectorySection.emergency),
                ),
              ),
            ],
          ),
        ],
      ),
    );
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

  List<Color> get _tileGradient {
    switch (section) {
      case DirectorySection.cafe:
        return const [Color(0xFFFFF8EE), Color(0xFFFFEED8)];
      case DirectorySection.medicine:
        return const [Color(0xFFEEFCF4), Color(0xFFD9F7E6)];
      case DirectorySection.masters:
        return const [Color(0xFFEFF6FF), Color(0xFFDCEBFF)];
      case DirectorySection.emergency:
        return const [Color(0xFFFFF1F3), Color(0xFFFFE2E7)];
    }
  }

  List<Color> get _iconGradient {
    switch (section) {
      case DirectorySection.cafe:
        return const [Color(0xFFFFB454), Color(0xFFF97316)];
      case DirectorySection.medicine:
        return const [Color(0xFF4ADE80), Color(0xFF16A34A)];
      case DirectorySection.masters:
        return const [Color(0xFF60A5FA), Color(0xFF2563EB)];
      case DirectorySection.emergency:
        return const [Color(0xFFFB7185), Color(0xFFEF4444)];
    }
  }

  IconData get _tileIcon {
    switch (section) {
      case DirectorySection.cafe:
        return Icons.restaurant_rounded;
      case DirectorySection.medicine:
        return Icons.local_hospital_rounded;
      case DirectorySection.masters:
        return Icons.handyman_rounded;
      case DirectorySection.emergency:
        return Icons.call_rounded;
    }
  }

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
