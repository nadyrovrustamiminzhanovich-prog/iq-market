import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:shimmer/shimmer.dart';

/// Просторный одноколоночный список «Популярные организации»
/// на вкладке «Полезное рядом» главного экрана.
class PopularOrganizationsHome extends StatelessWidget {
  final List<DirectoryItemModel> items;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<DirectoryItemModel> onItemTap;
  final VoidCallback onAddTap;
  final VoidCallback onViewAllTap;
  final String lang;
  final bool isFiltering;

  const PopularOrganizationsHome({
    super.key,
    required this.items,
    required this.isLoading,
    this.error,
    required this.onRetry,
    required this.onItemTap,
    required this.onAddTap,
    required this.onViewAllTap,
    required this.lang,
    this.isFiltering = false,
  });

  @override
  Widget build(BuildContext context) {
    final List<DirectoryItemModel> visibleItems =
        isFiltering ? items : items.take(12).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      TranslationService.t('popular_orgs', lang),
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF172033),
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    AppHaptics.light();
                    onViewAllTap();
                  },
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
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: Color(0xFF2563EB),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (isLoading)
          ...List.generate(3, (_) => const _PopularOrgSkeleton())
        else if (error != null && visibleItems.isEmpty)
          _buildErrorCard()
        else if (visibleItems.isEmpty)
          _buildEmptyCard()
        else
          ...visibleItems.map(
            (item) => _PopularOrgCard(
              item: item,
              lang: lang,
              onTap: () {
                AppHaptics.light();
                onItemTap(item);
              },
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6ECF5)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.store_mall_directory_outlined,
            size: 36,
            color: Color(0xFF94A3B8),
          ),
          const SizedBox(height: 8),
          Text(
            TranslationService.t('dir_popular_empty', lang),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: onAddTap,
            icon: const Icon(
              Icons.add_rounded,
              size: 18,
              color: Color(0xFF2563EB),
            ),
            label: Text(
              TranslationService.t('dir_add_btn', lang),
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2563EB),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6ECF5)),
      ),
      child: Column(
        children: [
          Text(
            TranslationService.t('error_loading_ads', lang),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: Text(
              TranslationService.t('try_again', lang),
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2563EB),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PopularOrgCard extends StatelessWidget {
  final DirectoryItemModel item;
  final String lang;
  final VoidCallback onTap;

  const _PopularOrgCard({
    required this.item,
    required this.lang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String categoryText = item.subCategory.trim().isNotEmpty
        ? item.subCategory.trim()
        : item.section.flatTitle(lang);

    final List<String> metaParts = [
      if (item.city.trim().isNotEmpty && item.city != 'Все') item.city.trim(),
      if (item.address.trim().isNotEmpty) item.address.trim(),
      if (item.is24Hours)
        TranslationService.t('dir_24h_short', lang)
      else if (item.workingHours.trim().isNotEmpty)
        item.workingHours.trim(),
    ];
    final String metaLine = metaParts.join(' · ');
    final String? photoUrl =
        item.photos.isNotEmpty && item.photos.first.trim().isNotEmpty
            ? item.photos.first.trim()
            : null;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6ECF5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF172033).withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: photoUrl != null
                        ? CachedNetworkImage(
                            imageUrl: photoUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => _thumbFallback(),
                            errorWidget: (_, __, ___) => _thumbFallback(),
                          )
                        : _thumbFallback(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF172033),
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (item.ratingAvg > 0) ...[
                            const Icon(
                              Icons.star_rounded,
                              size: 15,
                              color: Color(0xFFF5B014),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              item.ratingAvg.toStringAsFixed(1),
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            Text(
                              ' · ',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                          Flexible(
                            child: Text(
                              categoryText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (metaLine.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          metaLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: Color(0xFF94A3B8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _thumbFallback() {
    return Container(
      color: const Color(0xFFF2F6FE),
      alignment: Alignment.center,
      child: DirectorySectionIcon(
        section: item.section,
        size: 26,
        colorOverride: const Color(0xFF2563EB),
      ),
    );
  }
}

class _PopularOrgSkeleton extends StatelessWidget {
  const _PopularOrgSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Shimmer.fromColors(
        baseColor: const Color(0xFFE9EEF5),
        highlightColor: const Color(0xFFF6F8FB),
        child: Container(
          height: 88,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
