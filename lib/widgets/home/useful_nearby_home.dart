import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:provider/provider.dart';

/// Блок «Полезное рядом» на Главном экране (2x2 пастельные карточки с 3D-иконками):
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Заголовок секции с золотой искрой, изогнутой линией и кнопкой «+ Добавить»
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFFF59E0B),
                size: 20,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      TranslationService.t('useful_nearby', lang),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF0F172A),
                        letterSpacing: -0.3,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      width: 148,
                      height: 5,
                      child: CustomPaint(
                        painter: _CurvedUnderlinePainter(),
                      ),
                    ),
                  ],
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
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
          // 2x2 Bento-сетка
          Row(
            children: [
              Expanded(
                child: _DirectoryHomeCard(
                  section: DirectorySection.cafe,
                  lang: lang,
                  onTap: () => onSectionTap(DirectorySection.cafe),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DirectoryHomeCard(
                  section: DirectorySection.medicine,
                  lang: lang,
                  onTap: () => onSectionTap(DirectorySection.medicine),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _DirectoryHomeCard(
                  section: DirectorySection.masters,
                  lang: lang,
                  onTap: () => onSectionTap(DirectorySection.masters),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DirectoryHomeCard(
                  section: DirectorySection.emergency,
                  lang: lang,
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

class _DirectoryHomeCard extends StatelessWidget {
  final DirectorySection section;
  final String lang;
  final VoidCallback onTap;

  const _DirectoryHomeCard({
    required this.section,
    required this.lang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final gradientColors = section.gradientColors;
    final borderColor = section.borderColor;
    final accentColor = section.accentColor;
    final title = section.homeTitle(lang);
    final isSingleLineTitle = !title.contains('\n');
    final isCompact = MediaQuery.sizeOf(context).width < 360;

    return Container(
      constraints: const BoxConstraints(minHeight: 96),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            AppHaptics.light();
            onTap();
          },
          child: Padding(
            padding: isCompact
                ? const EdgeInsets.fromLTRB(4, 8, 5, 8)
                : const EdgeInsets.fromLTRB(5, 8, 7, 8),
            child: Row(
              children: [
                // 3D-иконка слева
                SizedBox(
                  width: isCompact ? 40 : 50,
                  height: isCompact ? 48 : 60,
                  child: Image.asset(
                    section.assetPath,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      section.fallbackIcon,
                      size: 32,
                      color: accentColor,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                // Название и короткое описание
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (isSingleLineTitle)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                              height: 1.12,
                            ),
                          ),
                        )
                      else
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                            height: 1.12,
                          ),
                        ),
                      const SizedBox(height: 3),
                      Text(
                        section.subtitle(lang),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF475569),
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 3),
                // Белый кружок со стрелкой справа
                Container(
                  width: isCompact ? 18 : 21,
                  height: isCompact ? 18 : 21,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 14,
                    color: accentColor,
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

class _CurvedUnderlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFBBF24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(0, size.height * 0.75)
      ..quadraticBezierTo(
        size.width * 0.5,
        0,
        size.width,
        size.height * 0.65,
      );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
