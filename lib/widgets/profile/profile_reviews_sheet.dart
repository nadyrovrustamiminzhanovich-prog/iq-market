import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/models/review_model.dart';
import 'package:iqmarket/services/review_service.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/translations/profile_strings.dart';
import 'package:iqmarket/screens/product_details_screen.dart';
import 'package:iqmarket/widgets/secure_image_viewer.dart';
import 'package:iqmarket/theme/app_colors.dart';

class ProfileReviewsSheet {
  static void show({
    required BuildContext context,
    required String userId,
    required String lang,
    required bool isDark,
  }) {
    final surfaceColor = AppColors.surface(isDark);
    final txtColor = AppColors.text(isDark);
    final subtxtColor = AppColors.subtext(isDark);
    final primaryColor = AppColors.primary;

    String t(String key) {
      return profileStrings[key]?[lang] ?? profileStrings[key]?['Русский'] ?? key;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.8,
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(35)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: subtxtColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Text(
                    t('my_reviews'),
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: txtColor,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: txtColor),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: StreamBuilder<List<ReviewModel>>(
                stream: ReviewService.getUserReviewsStream(userId),
                builder: (streamCtx, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final reviews = snapshot.data ?? [];
                  if (reviews.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.rate_review_outlined,
                            size: 70,
                            color: subtxtColor.withValues(alpha: 0.3),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            t('no_reviews_yet'),
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: subtxtColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: reviews.length,
                    separatorBuilder: (c, i) => const SizedBox(height: 16),
                    itemBuilder: (itemCtx, index) {
                      final r = reviews[index];
                      return Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.03)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: subtxtColor.withValues(alpha: 0.08)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    r.fromUserName,
                                    style: GoogleFonts.inter(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: txtColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${r.timestamp.day.toString().padLeft(2, '0')}.${r.timestamp.month.toString().padLeft(2, '0')}.${r.timestamp.year}',
                                  style: GoogleFonts.inter(fontSize: 11, color: subtxtColor),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  i < r.rating ? Icons.star_rounded : Icons.star_outline_rounded,
                                  size: 16,
                                  color: const Color(0xFFF59E0B),
                                ),
                              ),
                            ),
                            if (r.adTitle.isNotEmpty || r.adId.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () async {
                                    if (r.adId.isEmpty) return;
                                    try {
                                      final ad = await AdService.getAdById(r.adId);
                                      if (ad != null && context.mounted) {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => ProductDetailsScreen(
                                              ad: ad,
                                              onReport: (_) {},
                                              lang: lang,
                                              heroPrefix: 'my_review_ad_${r.adId}',
                                            ),
                                          ),
                                        );
                                      } else if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              lang == 'Қазақша'
                                                  ? 'Хабарландыру табылмады немесе өшірілген'
                                                  : lang == 'Уйғурчә'
                                                      ? 'Елан тепилмиди йаки өчүрүлгән'
                                                      : 'Объявление не найдено или удалено',
                                            ),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      debugPrint('Error opening ad from review: $e');
                                    }
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.shopping_bag_outlined, size: 14, color: primaryColor),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            '${t('for_ad')}: ${r.adTitle.isNotEmpty ? r.adTitle : "Объявление"}',
                                            style: GoogleFonts.inter(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: primaryColor,
                                              decoration: TextDecoration.underline,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(Icons.arrow_forward_ios_rounded, size: 11, color: primaryColor),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Text(
                              r.comment,
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                color: txtColor.withValues(alpha: 0.8),
                                height: 1.5,
                              ),
                            ),
                            if (r.images.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 60,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: r.images.length.clamp(0, 4),
                                  itemBuilder: (listCtx, i) => GestureDetector(
                                    onTap: () {
                                      final url = r.images[i];
                                      if (url.isNotEmpty && url.startsWith('http')) {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => SecureImageViewerScreen(
                                              imageUrl: url,
                                              heroTag: 'review_photo_${r.id}_$i',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                    child: Container(
                                      width: 60,
                                      margin: const EdgeInsets.only(right: 8),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        image: (r.images[i].isNotEmpty && r.images[i].startsWith('http'))
                                            ? DecorationImage(image: NetworkImage(r.images[i]), fit: BoxFit.cover)
                                            : null,
                                        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[200],
                                      ),
                                      child: (r.images[i].isEmpty || !r.images[i].startsWith('http'))
                                          ? const Icon(Icons.broken_image_rounded, size: 20, color: Colors.grey)
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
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
