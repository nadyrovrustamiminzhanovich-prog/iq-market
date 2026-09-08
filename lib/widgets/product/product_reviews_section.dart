import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/review_model.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';

class ProductReviewsSection extends StatelessWidget {
  final Stream<List<ReviewModel>> reviewsStream;
  final AdModel ad;
  final UserModel? seller;
  final String lang;
  final bool isArchived;
  final bool isAdmin;
  final void Function(ReviewModel review) onDeleteReview;
  final void Function(String url) onImageTap;
  final VoidCallback onLeaveReview;

  const ProductReviewsSection({
    super.key,
    required this.reviewsStream,
    required this.ad,
    this.seller,
    required this.lang,
    this.isArchived = false,
    this.isAdmin = false,
    required this.onDeleteReview,
    required this.onImageTap,
    required this.onLeaveReview,
  });

  String _formatRelativeDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 365) {
      return '${(difference.inDays / 365).floor()} г. назад';
    } else if (difference.inDays > 30) {
      return '${(difference.inDays / 30).floor()} мес. назад';
    } else if (difference.inDays > 0) {
      return '${difference.inDays} дн. назад';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ч. назад';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} мин. назад';
    } else {
      return 'Только что';
    }
  }

  Widget _buildLeaveReviewButton() => SizedBox(
        width: double.infinity,
        height: 54,
        child: OutlinedButton.icon(
          onPressed: onLeaveReview,
          icon: const Icon(Icons.rate_review_rounded),
          label: Text(TranslationService.t('leave_review', lang)),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF4A80F0),
            side: const BorderSide(color: Color(0xFF4A80F0)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      );

  Widget _buildReviewItem(BuildContext context, ReviewModel review) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        review.fromUserName,
                        style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatRelativeDate(review.timestamp),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.grey[500],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isAdmin) ...[
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                    onPressed: () => onDeleteReview(review),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 8),
                ],
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    5,
                    (i) => Icon(
                      Icons.star_rounded,
                      size: 14,
                      color: i < review.rating ? Colors.orange : Colors.grey[300],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(review.comment, style: GoogleFonts.inter(fontSize: 14, color: Colors.grey[700])),
            if (review.images.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 80,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: review.images.length,
                  itemBuilder: (context, i) => GestureDetector(
                    onTap: () {
                      final url = review.images[i];
                      if (url.isNotEmpty && url.startsWith('http')) {
                        onImageTap(url);
                      }
                    },
                    child: Container(
                      width: 80,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        image: (review.images[i].isNotEmpty && review.images[i].startsWith('http'))
                            ? DecorationImage(
                                image: ResizeImage(
                                  CachedNetworkImageProvider(review.images[i]),
                                  width: 200,
                                ),
                                fit: BoxFit.cover,
                              )
                            : null,
                        color: Colors.grey[200],
                      ),
                      child: (review.images[i].isEmpty || !review.images[i].startsWith('http'))
                          ? const Icon(Icons.broken_image_rounded, size: 20, color: Colors.grey)
                          : null,
                    ),
                  ),
                ),
              ),
            ],
            const Divider(height: 24),
          ],
        ),
      );

  void _showAllReviewsSheet(BuildContext context, List<ReviewModel> reviews) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(
                    TranslationService.t('all_reviews_title', lang).replaceAll('{count}', reviews.length.toString()),
                    style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: reviews.length,
                itemBuilder: (context, index) => _buildReviewItem(context, reviews[index]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                TranslationService.t('reviews', lang),
                style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              if (seller != null)
                Row(
                  children: [
                    const Icon(Icons.star_rounded, color: Colors.orange, size: 20),
                    const SizedBox(width: 4),
                    Text(
                      (seller!.reviewsCount < 5 ? 5.0 : seller!.rating).toStringAsFixed(1),
                      style: GoogleFonts.inter(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          StreamBuilder<List<ReviewModel>>(
            stream: reviewsStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final reviews = snapshot.data ?? [];

              final bool isMyAd = UserService.currentUid == ad.userId;
              final bool hasReviewedThisAd = UserService.currentUid != null &&
                  reviews.any((r) => r.fromUserId == UserService.currentUid && r.adId == ad.id);
              final bool canLeaveReview = !isMyAd && !hasReviewedThisAd && !isArchived;

              if (reviews.isEmpty) {
                return Column(
                  children: [
                    Center(child: Text(TranslationService.t('reviews_empty', lang))),
                    const SizedBox(height: 20),
                    if (canLeaveReview) _buildLeaveReviewButton(),
                  ],
                );
              }
              return Column(
                children: [
                  ...reviews.take(3).map((r) => _buildReviewItem(context, r)),
                  if (reviews.length > 3)
                    TextButton(
                      onPressed: () => _showAllReviewsSheet(context, reviews),
                      child: Text(
                        TranslationService.t('see_all_reviews', lang).replaceAll('{count}', reviews.length.toString()),
                        style: const TextStyle(color: Color(0xFF4A80F0), fontWeight: FontWeight.bold),
                      ),
                    ),
                  const SizedBox(height: 16),
                  if (canLeaveReview) _buildLeaveReviewButton(),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
