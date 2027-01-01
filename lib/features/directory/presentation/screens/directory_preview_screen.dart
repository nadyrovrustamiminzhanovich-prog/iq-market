import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/widgets/whatsapp_icon.dart';
import 'package:provider/provider.dart';

/// Экран предпросмотра карточки организации/услуги перед отправкой на модерацию
/// или публикацией. Поддерживает ещё не загруженные локальные `File` фото.
class DirectoryPreviewScreen extends StatefulWidget {
  final DirectoryItemModel draftItem;
  final List<DirectoryPhotoSource> coverSources;
  final List<({DirectoryMenuItem item, List<File> localPhotos})> menuEntries;
  final String submitLabel;
  final VoidCallback onConfirmSubmit;

  const DirectoryPreviewScreen({
    super.key,
    required this.draftItem,
    required this.coverSources,
    this.menuEntries = const [],
    required this.submitLabel,
    required this.onConfirmSubmit,
  });

  @override
  State<DirectoryPreviewScreen> createState() => _DirectoryPreviewScreenState();
}

class _DirectoryPreviewScreenState extends State<DirectoryPreviewScreen> {
  int _photoIndex = 0;

  DirectoryItemModel get _item => widget.draftItem;
  bool get _hasCatalogSection =>
      _item.section == DirectorySection.cafe ||
      _item.section == DirectorySection.hotSprings ||
      _item.section == DirectorySection.hotels ||
      _item.section == DirectorySection.flowers;

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<AppConfigProvider>(context).language;
    final title = _item.title.trim().isNotEmpty
        ? DirectoryActionHelpers.capitalizeFirst(_item.title)
        : TranslationService.t('dir_preview_untitled', lang);
    final openStatus = DirectoryScheduleHelpers.evaluateOpenStatus(
      _item.workingHours,
      is24Hours: _item.is24Hours,
    );

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: AppColors.textDark,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          TranslationService.t('dir_preview_title', lang),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            width: double.infinity,
            color: AppColors.primaryLight,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              children: [
                const Icon(
                  Icons.visibility_outlined,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    TranslationService.t('dir_preview_banner', lang),
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildHeroGallery(title),
          _buildSummaryCard(lang, title, openStatus),
          if (_hasCatalogSection && widget.menuEntries.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildMenuPreview(lang),
          ],
          const SizedBox(height: 12),
          _buildAboutPreview(lang, openStatus),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.borderLight)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textDark,
                      side: const BorderSide(color: AppColors.borderLight),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        TranslationService.t('dir_preview_edit_btn', lang),
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onConfirmSubmit();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.submitLabel,
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroGallery(String title) {
    final sources = widget.coverSources.where((s) => s.isValid).toList();
    final hasPhotos = sources.isNotEmpty;
    final double height = hasPhotos ? 228 : 150;

    return Stack(
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: hasPhotos
              ? PageView.builder(
                  itemCount: sources.length,
                  onPageChanged: (i) => setState(() => _photoIndex = i),
                  itemBuilder: (_, index) {
                    final src = sources[index];
                    return GestureDetector(
                      onTap: () => DirectoryPhotoViewer.openSources(
                        context,
                        sources,
                        initialIndex: index,
                        title: title,
                      ),
                      child: src.file != null
                          ? Image.file(src.file!, fit: BoxFit.cover)
                          : CachedNetworkImage(
                              imageUrl: src.url!,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => _pastelBanner(),
                            ),
                    );
                  },
                )
              : _pastelBanner(),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: 20,
          child: IgnorePointer(
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
            ),
          ),
        ),
        if (hasPhotos && sources.length > 1)
          Positioned(
            bottom: 30,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(sources.length, (i) {
                  final active = i == _photoIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: active
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),
          ),
        if (hasPhotos)
          Positioned(
            bottom: 26,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.58),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                '${_photoIndex + 1}/${sources.length}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _pastelBanner() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _item.section.gradientColors,
        ),
      ),
      child: Center(
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.86),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: DirectorySectionIcon(section: _item.section, size: 42),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    String lang,
    String title,
    DirectoryOpenStatus openStatus,
  ) {
    final bool hasStatus = openStatus.isOpen != null;
    final bool isOpen = openStatus.isOpen == true;
    final bool isOnBreak = openStatus.isOnBreak;
    final Color statusFg = isOnBreak
        ? const Color(0xFFD97706)
        : (isOpen ? AppColors.success : AppColors.danger);
    final Color statusBg = isOnBreak
        ? const Color(0xFFFEF3C7)
        : (isOpen ? AppColors.successLight : AppColors.dangerLight);
    final String statusLabel = openStatus.is24Hours
        ? '24/7'
        : (isOnBreak
            ? TranslationService.t('dir_on_break', lang)
            : TranslationService.t(
                isOpen ? 'dir_open_now' : 'dir_closed_now',
                lang,
              ));
    final String locationText = _item.address.isNotEmpty
        ? '${DirectoryActionHelpers.capitalizeFirst(_item.address)} • ${_item.city}'
        : _item.city;
    final bool has2Gis = _item.address.isNotEmpty || _item.twoGisUrl.isNotEmpty;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                    height: 1.2,
                  ),
                ),
              ),
              if (hasStatus)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: statusFg,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        statusLabel,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: statusFg,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (_item.subCategory.isNotEmpty || _item.hasDelivery) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_item.subCategory.isNotEmpty)
                  Text(
                    TranslationService.translateDirectorySubCategory(
                      _item.subCategory,
                      lang,
                    ),
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF475467),
                    ),
                  ),
                if (_item.hasDelivery)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.successLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      TranslationService.translateDeliveryLabel(
                        _item.deliveryType,
                        lang,
                        compact: true,
                      ),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.success,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (locationText.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.location_on_rounded,
                    size: 16,
                    color: AppColors.subtextLight,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    locationText,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.subtextLight,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_item.phone.isNotEmpty) ...[
            const SizedBox(height: 16),
            _previewActionPill(
              icon: Icons.call_rounded,
              label: TranslationService.t('dir_call', lang),
              bg: AppColors.primary,
              fg: Colors.white,
              height: 50,
            ),
          ],
          if (_item.whatsapp.isNotEmpty || has2Gis) ...[
            SizedBox(height: _item.phone.isNotEmpty ? 10 : 16),
            Row(
              children: [
                if (_item.whatsapp.isNotEmpty)
                  Expanded(
                    child: _previewActionPill(
                      leading: const WhatsAppIcon(size: 20),
                      label: TranslationService.t('dir_whatsapp', lang),
                      bg: const Color(0xFFE7F8EE),
                      fg: AppColors.textDark,
                      iconColor: AppColors.success,
                      height: 48,
                    ),
                  ),
                if (_item.whatsapp.isNotEmpty && has2Gis)
                  const SizedBox(width: 10),
                if (has2Gis)
                  Expanded(
                    child: _previewActionPill(
                      icon: Icons.location_on_rounded,
                      label: TranslationService.t('dir_2gis', lang),
                      bg: AppColors.primaryLight,
                      fg: AppColors.textDark,
                      iconColor: AppColors.primary,
                      height: 48,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _previewActionPill({
    IconData? icon,
    Widget? leading,
    required String label,
    required Color bg,
    required Color fg,
    Color? iconColor,
    double height = 42,
  }) {
    return Container(
      width: double.infinity,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leading != null)
            leading
          else if (icon != null)
            Icon(icon, size: 18, color: iconColor ?? fg),
          const SizedBox(width: 6),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuPreview(String lang) {
    final headerKey = (_item.section == DirectorySection.hotSprings ||
            _item.section == DirectorySection.hotels)
        ? 'dir_price_list'
        : _item.section == DirectorySection.flowers
            ? 'dir_catalog_tab'
            : 'dir_menu';
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${TranslationService.t(headerKey, lang)} (${widget.menuEntries.length})',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 10),
          for (final entry in widget.menuEntries) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bgLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                children: [
                  if (entry.localPhotos.isNotEmpty ||
                      entry.item.allPhotos.isNotEmpty) ...[
                    Builder(
                      builder: (ctx) {
                        final sources = [
                          ...entry.item.allPhotos.map(DirectoryPhotoSource.url),
                          ...entry.localPhotos.map(DirectoryPhotoSource.file),
                        ];
                        final first = sources.first;
                        return GestureDetector(
                          onTap: () => DirectoryPhotoViewer.openSources(
                            ctx,
                            sources,
                            title: entry.item.name,
                            subtitle: DirectoryActionHelpers.formatTenge(
                              entry.item.price,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 56,
                              height: 56,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  first.file != null
                                      ? Image.file(
                                          first.file!,
                                          fit: BoxFit.cover,
                                        )
                                      : CachedNetworkImage(
                                          imageUrl: first.url!,
                                          fit: BoxFit.cover,
                                          errorWidget: (_, __, ___) =>
                                              Container(
                                            color: AppColors.bgLight,
                                            child: const Icon(
                                              Icons.restaurant_menu_rounded,
                                              color: AppColors.subtextDark,
                                            ),
                                          ),
                                        ),
                                  if (sources.length > 1)
                                    Positioned(
                                      right: 2,
                                      bottom: 2,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.68),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${sources.length}',
                                          style: GoogleFonts.inter(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DirectoryActionHelpers.capitalizeFirst(
                            entry.item.name,
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DirectoryActionHelpers.formatTenge(entry.item.price),
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        if (entry.item.description.trim().isNotEmpty &&
                            entry.item.description.trim().toLowerCase() !=
                                entry.item.name.trim().toLowerCase()) ...[
                          const SizedBox(height: 2),
                          Text(
                            DirectoryActionHelpers.capitalizeFirst(
                              entry.item.description,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.subtextLight,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAboutPreview(String lang, DirectoryOpenStatus openStatus) {
    final bool hasHotSpringsTags =
        (_item.section == DirectorySection.hotSprings ||
                _item.section == DirectorySection.hotels ||
                _item.section == DirectorySection.flowers) &&
            _item.tags.isNotEmpty;
    final validSources = widget.coverSources.where((s) => s.isValid).toList();

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            TranslationService.t('dir_about_tab', lang),
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          if (_item.description.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              DirectoryActionHelpers.capitalizeFirst(_item.description),
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                height: 1.45,
                color: AppColors.textDark,
              ),
            ),
          ],
          if (validSources.isNotEmpty) ...[
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final double tileWidth = ((constraints.maxWidth - 16) / 3)
                    .floorToDouble()
                    .clamp(0.0, 200.0);
                const double tileHeight = 84;
                Widget buildThumb(int index) {
                  final src = validSources[index];
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: tileWidth,
                      height: tileHeight,
                      child: src.file != null
                          ? Image.file(src.file!, fit: BoxFit.cover)
                          : CachedNetworkImage(
                              imageUrl: src.url!,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Container(
                                color: AppColors.bgLight,
                              ),
                            ),
                    ),
                  );
                }

                if (validSources.length <= 3) {
                  return Row(
                    children: [
                      for (int i = 0; i < validSources.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        buildThumb(i),
                      ],
                    ],
                  );
                }

                return SizedBox(
                  height: tileHeight,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: validSources.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, index) => buildThumb(index),
                  ),
                );
              },
            ),
          ],
          if (_item.workingHours.isNotEmpty || _item.is24Hours) ...[
            const SizedBox(height: 12),
            _infoLine(
              Icons.access_time_rounded,
              TranslationService.t('dir_hours_label', lang),
              openStatus.is24Hours
                  ? TranslationService.t('dir_open_247', lang)
                  : _item.workingHours,
            ),
          ],
          if (_item.phone.isNotEmpty) ...[
            const SizedBox(height: 10),
            _infoLine(
              Icons.call_rounded,
              TranslationService.t('dir_phone_short', lang),
              _item.phone,
            ),
          ],
          if (_item.whatsapp.isNotEmpty) ...[
            const SizedBox(height: 10),
            _infoLine(
              null,
              TranslationService.t('dir_whatsapp', lang),
              _item.whatsapp,
              leading: const WhatsAppIcon(size: 18),
            ),
          ],
          if (_item.paymentMethods.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _item.paymentMethods
                  .map(
                    (p) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.successLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        TranslationService.translateDirectorySubCategory(
                          p,
                          lang,
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (hasHotSpringsTags) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _item.tags
                  .map(
                    (t) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        TranslationService.translateDirectorySubCategory(
                          t,
                          lang,
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoLine(
    IconData? icon,
    String label,
    String value, {
    Widget? leading,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        leading ??
            (icon != null
                ? Icon(icon, size: 18, color: AppColors.primary)
                : const SizedBox(width: 18)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                  color: AppColors.subtextLight,
                ),
              ),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
