import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';

enum _PromoBannerVariant { ads, usefulNearby }

/// Компактный синий промо-баннер на главном экране для вкладок
/// «Объявления» и «Полезное рядом».
class HomePromoBanner extends StatelessWidget {
  final _PromoBannerVariant _variant;
  final String lang;
  final VoidCallback onTap;

  const HomePromoBanner.ads({
    super.key,
    required this.lang,
    required this.onTap,
  }) : _variant = _PromoBannerVariant.ads;

  const HomePromoBanner.usefulNearby({
    super.key,
    required this.lang,
    required this.onTap,
  }) : _variant = _PromoBannerVariant.usefulNearby;

  @override
  Widget build(BuildContext context) {
    final bool isAds = _variant == _PromoBannerVariant.ads;
    final String title = TranslationService.t(
      isAds ? 'home_post_ad_banner_title' : 'home_useful_banner_title',
      lang,
    );
    final String? subtitle = isAds
        ? null
        : TranslationService.t('home_useful_banner_sub', lang);
    final String buttonText = TranslationService.t(
      isAds ? 'home_post_ad_banner_btn' : 'home_useful_banner_btn',
      lang,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color(0xFF0A58FA),
              Color(0xFF2680FF),
              Color(0xFF4BB1FF),
            ],
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              AppHaptics.light();
              onTap();
            },
            child: Stack(
              children: [
                Positioned(
                  right: -4,
                  top: 0,
                  bottom: 0,
                  width: 104,
                  child: IgnorePointer(
                    child: isAds
                        ? const _AdsBannerArt()
                        : const _UsefulBannerArt(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 108, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.2,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: Colors.white.withValues(alpha: 0.90),
                            height: 1.2,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0B3EA8)
                                  .withValues(alpha: 0.14),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.add_rounded,
                              size: 15,
                              color: Color(0xFF145BE8),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                buttonText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF145BE8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _AdsBannerArt extends StatelessWidget {
  const _AdsBannerArt();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          right: -12,
          top: -18,
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
        ),
        Positioned(
          right: 12,
          bottom: -10,
          child: Container(
            width: 28,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        Positioned(
          right: 44,
          bottom: -14,
          child: Container(
            width: 24,
            height: 28,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        Positioned(
          right: 18,
          top: 0,
          bottom: 0,
          child: Center(
            child: Transform.rotate(
              angle: -math.pi / 12,
              child: const Icon(
                Icons.campaign_rounded,
                size: 56,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _UsefulBannerArt extends StatelessWidget {
  const _UsefulBannerArt();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          right: -14,
          top: -16,
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
        ),
        Positioned(
          right: 48,
          bottom: 12,
          child: Icon(
            Icons.storefront_rounded,
            size: 32,
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
        Positioned(
          right: 10,
          top: 16,
          child: Icon(
            Icons.build_rounded,
            size: 20,
            color: Colors.white.withValues(alpha: 0.75),
          ),
        ),
        const Positioned(
          right: 18,
          bottom: 24,
          child: Icon(
            Icons.location_on_rounded,
            size: 50,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
