import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/models/ad_photo_entry.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/widgets/post_ad/post_ad_image_item.dart';

class ImagePickerSection extends StatelessWidget {
  final List<AdPhotoEntry> photos;
  final File? videoFile;
  final String? existingVideoUrl;
  final VoidCallback onPickImages;
  final VoidCallback onPickVideo;
  final void Function(int index) onRemovePhoto;
  final void Function(int oldIndex, int newIndex) onReorderPhotos;
  final void Function(int index) onMakeCover;
  final VoidCallback onRemoveVideo;
  final VoidCallback? onRemoveExistingVideo;

  const ImagePickerSection({
    super.key,
    required this.photos,
    this.videoFile,
    this.existingVideoUrl,
    required this.onPickImages,
    required this.onPickVideo,
    required this.onRemovePhoto,
    required this.onReorderPhotos,
    required this.onMakeCover,
    required this.onRemoveVideo,
    this.onRemoveExistingVideo,
  });

  String _reorderHint(String lang) {
    if (lang == 'Қазақша') {
      return 'Суреттердің орнын ауыстыру үшін ұстап тұрып жылжытыңыз, басты ету үшін түртіңіз';
    }
    if (lang == 'Уйғурчә') {
      return 'Рәсимләрни йөткәш үчүн бесип туруң, баш рәсим қилиш үчүн чекиң';
    }
    return 'Удерживайте фото, чтобы поменять порядок, или нажмите — сделать обложкой';
  }

  @override
  Widget build(BuildContext context) {
    final config = Provider.of<AppConfigProvider>(context);
    final lang = config.language;
    final bool hasVideo = videoFile != null || existingVideoUrl != null;
    final bool hasMedia = photos.isNotEmpty || hasVideo;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildPhotoCard(lang)),
            const SizedBox(width: 12),
            Expanded(child: _buildVideoCard(lang)),
          ],
        ),
        if (hasMedia) ...[
          const SizedBox(height: 20),
          SizedBox(
            height: 112,
            child: Row(
              children: [
                if (videoFile != null)
                  _videoPreview(onRemoveVideo)
                else if (existingVideoUrl != null)
                  _videoPreview(onRemoveExistingVideo ?? onRemoveVideo),
                if (photos.isNotEmpty)
                  Expanded(
                    child: ReorderableListView.builder(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: photos.length,
                      onReorder: (oldIndex, newIndex) {
                        HapticFeedback.mediumImpact();
                        onReorderPhotos(oldIndex, newIndex);
                      },
                      proxyDecorator: (child, index, animation) {
                        return AnimatedBuilder(
                          animation: animation,
                          builder: (context, childWidget) => Transform.scale(
                            scale: 1.05,
                            child: Material(
                              color: Colors.transparent,
                              elevation: 6,
                              borderRadius: BorderRadius.circular(16),
                              child: childWidget,
                            ),
                          ),
                          child: child,
                        );
                      },
                      itemBuilder: (context, index) {
                        final entry = photos[index];
                        return ReorderableDelayedDragStartListener(
                          key: ValueKey(entry.stableKey),
                          index: index,
                          child: PostAdImageItem(
                            photo: entry,
                            index: index,
                            isFirst: index == 0,
                            onRemove: () => onRemovePhoto(index),
                            onMakeCover: () => onMakeCover(index),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (photos.length > 1) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.swap_horiz_rounded, size: 15, color: Color(0xFF4A80F0)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _reorderHint(lang),
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: const Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F5FF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(Icons.info, size: 18, color: Color(0xFF1A73E8)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  TranslationService.t('media_hint', lang),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFF1E3A8A),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _videoPreview(VoidCallback onRemove) {
    return Container(
      width: 100,
      height: 110,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF6366F1).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
      ),
      child: Stack(
        children: [
          const Center(child: Icon(Icons.videocam_rounded, color: Color(0xFF6366F1))),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Icon(Icons.close, size: 14, color: Colors.red),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCard(String lang) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEBF3FF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD6E4FF), width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onPickImages,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD2E3FC),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.image_rounded, color: Color(0xFF1A73E8), size: 24),
                  ),
                  Positioned(
                    bottom: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Color(0xFF1A73E8),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add, color: Colors.white, size: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                TranslationService.t('photo_title', lang),
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                TranslationService.t('photo_desc', lang),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: const Color(0xFF64748B),
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoCard(String lang) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF3EFFF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDE9FE), width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onPickVideo,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8E0FF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.videocam_rounded, color: Color(0xFF7C3AED), size: 24),
                  ),
                  Positioned(
                    bottom: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Color(0xFF7C3AED),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add, color: Colors.white, size: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                TranslationService.t('video_title', lang),
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                TranslationService.t('video_desc', lang),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: const Color(0xFF64748B),
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
