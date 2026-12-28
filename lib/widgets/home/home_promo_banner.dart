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
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color(0xFF185CEB),
              Color(0xFF277CF9),
              Color(0xFF3C9BFF),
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
                  width: 110,
                  child: IgnorePointer(
                    child: isAds
                        ? const _AdsBannerArt()
                        : const _UsefulBannerArt(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 15, 112, 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.2,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: Colors.white.withValues(alpha: 0.90),
                            height: 1.22,
                          ),
                        ),
                      ],
                      const SizedBox(height: 11),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0B3EA8)
                                  .withValues(alpha: 0.16),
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
                              size: 16,
                              color: Color(0xFF1D5EEB),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                buttonText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1D5EEB),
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
          right: -18,
          top: -22,
          child: Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
        ),
        Positioned(
          right: -4,
          bottom: -24,
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.10),
            ),
          ),
        ),
        Positioned(
          right: 78,
          top: 26,
          child: Transform.rotate(
            angle: -math.pi / 7,
            child: Container(
              width: 14,
              height: 3.5,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
        Positioned(
          right: 83,
          top: 42,
          child: Container(
            width: 16,
            height: 3.5,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        Positioned(
          right: 78,
          top: 58,
          child: Transform.rotate(
            angle: math.pi / 7,
            child: Container(
              width: 14,
              height: 3.5,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          top: 0,
          bottom: 0,
          child: Center(
            child: Transform.rotate(
              angle: -math.pi / 12,
              child: const Icon(
                Icons.campaign_rounded,
                size: 62,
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
          right: -18,
          top: -20,
          child: Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 14,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..rotateZ(-0.14)
              ..multiply(Matrix4.diagonal3Values(1.0, 0.56, 1.0)),
            child: Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0A3A9E).withValues(alpha: 0.22),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 37,
                    child: Container(
                      height: 3,
                      color: const Color(0xFFBFDBFE),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: 37,
                    child: Container(
                      width: 3,
                      color: const Color(0xFFBFDBFE),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const Positioned(
          right: 26,
          bottom: 34,
          child: Icon(
            Icons.location_on_rounded,
            size: 56,
            color: Colors.white,
            shadows: [
              Shadow(
                color: Color(0x400A3A9E),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
