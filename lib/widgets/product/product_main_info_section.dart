import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/translation_service.dart';

class ProductMainInfoSection extends StatelessWidget {
  final AdModel ad;
  final AdModel? updatedAd;
  final bool isFree;
  final bool isMyAd;
  final bool isArchived;
  final bool isAdmin;
  final String lang;
  final VoidCallback onBargainTap;
  final VoidCallback? onViewsTap;
  final String Function(DateTime) formatDate;

  const ProductMainInfoSection({
    super.key,
    required this.ad,
    this.updatedAd,
    required this.isFree,
    required this.isMyAd,
    required this.isArchived,
    required this.isAdmin,
    required this.lang,
    required this.onBargainTap,
    this.onViewsTap,
    required this.formatDate,
  });

  bool get _isLostFound => ad.category == 'Бюро находок';

  String _formatPrice(double price) {
    return price > 0
        ? '${NumberFormat.decimalPattern('ru').format(price.toInt())} ₸'
        : TranslationService.t('by_agreement', lang);
  }

  String _getCategoryTranslation(String categoryId) {
    try {
      final cat = CategoryData.categories.firstWhere((c) => c.id == categoryId);
      if (lang == 'Уйғурчә') return cat.ug.isNotEmpty ? cat.ug : cat.ru;
      if (lang == 'Қазақша') return cat.kz.isNotEmpty ? cat.kz : cat.ru;
      return cat.ru;
    } catch (_) {
      return TranslationService.t(categoryId, lang);
    }
  }

  Widget _tagChip({required String label}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF667085),
          ),
        ),
      );

  Widget _buildBargainSection(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: onBargainTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2864E8),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.sell_rounded, size: 18),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      TranslationService.t('bargain_propose', lang),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  title: Row(
                    children: [
                      const Icon(Icons.sell_rounded, color: Color(0xFF2864E8)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          TranslationService.t('bargain_dialog_title', lang),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  content: Text(
                    TranslationService.t('bargain_dialog_desc', lang),
                    style: const TextStyle(height: 1.5, fontSize: 14),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(TranslationService.t('understood', lang)),
                    )
                  ],
                ),
              );
            },
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF2864E8).withValues(alpha: 0.2)),
              ),
              child: const Icon(Icons.help_outline_rounded, color: Color(0xFF2864E8), size: 22),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainInfo() => Container(
        width: double.infinity,
        color: Colors.white,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isLostFound && ad.price <= 0
                  ? (lang == 'Қазақша'
                      ? 'Табылған заттар'
                      : (lang == 'Уйғурчә' ? 'Тапилған нәрсиләр' : 'Бюро находок'))
                  : (isFree ? TranslationService.t('free', lang) : _formatPrice(ad.price)),
              style: GoogleFonts.inter(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: _isLostFound && ad.price <= 0
                    ? const Color(0xFFF59E0B)
                    : (isFree ? const Color(0xFF16A879) : const Color(0xFF2864E8)),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              ad.title,
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF172033),
                height: 1.25,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.location_on_rounded, size: 16, color: Color(0xFF2864E8)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    ad.location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFF667085),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    formatDate(ad.timestamp),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF94A3B8)),
                  ),
                ),
                if (isAdmin) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onViewsTap,
                    child: Container(
                      key: ValueKey('product_details_admin_views_${ad.id}'),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.visibility_outlined, size: 15, color: Color(0xFF2864E8)),
                          const SizedBox(width: 4),
                          Text(
                            '${(updatedAd?.views ?? ad.views)}',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: const Color(0xFF2864E8),
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 15, color: Color(0xFF2864E8)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );

  Widget _buildTags() => Container(
        width: double.infinity,
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _tagChip(label: _getCategoryTranslation(ad.category)),
            if (ad.condition != null && ad.condition!.isNotEmpty)
              _tagChip(
                label: ad.condition == 'Новый'
                    ? TranslationService.t('cond_new', lang)
                    : (ad.condition == 'Б/у'
                        ? TranslationService.t('cond_used', lang)
                        : ad.condition!),
              ),
            if (ad.isBargainAllowed) _tagChip(label: TranslationService.t('bargain_title', lang)),
          ],
        ),
      );

  Widget _buildDescription() => Container(
        width: double.infinity,
        color: Colors.white,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              TranslationService.t('description_label', lang),
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF172033),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              ad.description.isEmpty
                  ? TranslationService.t('no_description', lang)
                  : ad.description,
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF172033),
                height: 1.6,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildMainInfo(),
        if (!isMyAd && !isArchived && !isFree && !_isLostFound) _buildBargainSection(context),
        _buildTags(),
        const SizedBox(height: 10),
        _buildDescription(),
      ],
    );
  }
}
