import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_swipeable_photo_box.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/widgets/whatsapp_icon.dart';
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
  final bool isAdmin;
  final ValueChanged<DirectoryItemModel>? onViewsTap;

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
    this.isAdmin = false,
    this.onViewsTap,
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
              isAdmin: isAdmin,
              onViewsTap: onViewsTap != null ? () => onViewsTap!(item) : null,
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
  final bool isAdmin;
  final VoidCallback? onViewsTap;

  const _PopularOrgCard({
    required this.item,
    required this.lang,
    required this.onTap,
    this.isAdmin = false,
    this.onViewsTap,
  });

  @override
  Widget build(BuildContext context) {
    final String categoryText = item.subCategory.trim().isNotEmpty
        ? TranslationService.translateDirectorySubCategory(
            item.subCategory.trim(),
            lang,
          )
        : item.section.flatTitle(lang);

    final String locationPart = item.address.trim().isNotEmpty
        ? DirectoryActionHelpers.capitalizeFirst(item.address.trim())
        : (item.city.trim().isNotEmpty && item.city != 'Все'
            ? item.city.trim()
            : '');
    final String metaLine = [
      categoryText,
      if (locationPart.isNotEmpty) locationPart,
    ].join(' · ');

    final openStatus = DirectoryScheduleHelpers.evaluateOpenStatus(
      item.workingHours,
      is24Hours: item.is24Hours,
    );
    final bool hasStatus = openStatus.isOpen != null;
    final bool isOpen = openStatus.isOpen == true;
    final bool isOnBreak = openStatus.isOnBreak;
    final Color statusColor = isOnBreak
        ? const Color(0xFFD97706)
        : (isOpen ? const Color(0xFF16A879) : const Color(0xFFEF4444));
    final bool hasRating = item.ratingAvg > 0 && item.reviewsCount > 0;
    final bool hasPhone = item.phone.trim().isNotEmpty;
    final bool hasWa = item.whatsapp.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EDF8)),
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
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 102,
                  height: 98,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: DirectorySwipeablePhotoBox(
                          photos: item.photos,
                          borderRadius: BorderRadius.circular(14),
                          fallback: _thumbFallback(),
                          dotsAlignment: (isAdmin && !item.id.startsWith('default_'))
                              ? Alignment.bottomLeft
                              : Alignment.bottomCenter,
                          onTap: (_) => onTap(),
                        ),
                      ),
                      if (hasRating)
                        Positioned(
                          top: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 12.5,
                                  color: Color(0xFFF5B014),
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  item.ratingAvg.toStringAsFixed(1),
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF172033),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (isAdmin && !item.id.startsWith('default_'))
                        Positioned(
                          bottom: 6,
                          right: 6,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              AppHaptics.light();
                              onViewsTap?.call();
                            },
                            child: Container(
                              key: ValueKey(
                                  'popular_org_admin_views_${item.id}'),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.62),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.visibility_outlined,
                                    color: Colors.white,
                                    size: 11.5,
                                  ),
                                  const SizedBox(width: 3.5),
                                  Text(
                                    '${item.views}',
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      height: 1.1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        DirectoryActionHelpers.capitalizeFirst(item.title),
                        maxLines: 2,
                        softWrap: true,
                        style: GoogleFonts.inter(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF172033),
                          height: 1.2,
                        ),
                      ),
                      if (metaLine.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          metaLine,
                          maxLines: 2,
                          softWrap: true,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                      if (hasStatus) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6.5,
                              height: 6.5,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  isOnBreak
                                      ? TranslationService.t(
                                          'dir_on_break',
                                          lang,
                                        )
                                      : TranslationService.t(
                                          isOpen
                                              ? 'dir_open_now'
                                              : 'dir_closed_now',
                                          lang,
                                        ),
                                  maxLines: 1,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (hasPhone || hasWa) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (hasPhone)
                              Flexible(
                                child: SizedBox(
                                  height: 36,
                                  child: Material(
                                    color: const Color(0xFFEEF4FF),
                                    borderRadius: BorderRadius.circular(11),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(11),
                                      onTap: () =>
                                          DirectoryActionHelpers.callPhones(
                                        context,
                                        item.allPhones,
                                        lang: lang,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(11),
                                          border: Border.all(
                                            color: const Color(0xFFD4E4FD),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.call_rounded,
                                              size: 15,
                                              color: Color(0xFF1D5EEB),
                                            ),
                                            const SizedBox(width: 5),
                                            Flexible(
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  TranslationService.t(
                                                    'dir_call',
                                                    lang,
                                                  ),
                                                  maxLines: 1,
                                                  style: GoogleFonts.inter(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        const Color(0xFF1D5EEB),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (hasPhone && hasWa) const SizedBox(width: 8),
                            if (hasWa)
                              Tooltip(
                                message: TranslationService.t(
                                  'dir_whatsapp',
                                  lang,
                                ),
                                child: SizedBox(
                                  width: 38,
                                  height: 36,
                                  child: Material(
                                    color: const Color(0xFFE7F7EE),
                                    borderRadius: BorderRadius.circular(11),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(11),
                                      onTap: () =>
                                          DirectoryActionHelpers.openWhatsApp(
                                        context,
                                        item.whatsapp,
                                        title: item.title,
                                      ),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(11),
                                          border: Border.all(
                                            color: const Color(0xFFC6EED8),
                                          ),
                                        ),
                                        child: const Center(
                                          child: WhatsAppIcon(size: 22),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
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

  Widget _thumbFallback() {
    return Container(
      color: const Color(0xFFF5F7FA),
      alignment: Alignment.center,
      child: DirectorySectionIcon(
        section: item.section,
        size: 40,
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
