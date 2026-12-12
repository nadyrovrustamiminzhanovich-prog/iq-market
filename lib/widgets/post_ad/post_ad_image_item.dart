import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/models/ad_photo_entry.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';

class PostAdImageItem extends StatelessWidget {
  final AdPhotoEntry photo;
  final int index;
  final bool isFirst;
  final VoidCallback onRemove;
  final VoidCallback? onMakeCover;

  const PostAdImageItem({
    super.key,
    required this.photo,
    required this.index,
    required this.isFirst,
    required this.onRemove,
    this.onMakeCover,
  });

  @override
  Widget build(BuildContext context) {
    final config = Provider.of<AppConfigProvider>(context);
    final lang = config.language;

    return GestureDetector(
      onTap: isFirst || onMakeCover == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onMakeCover!();
            },
      child: Container(
        width: 100,
        height: 110,
        margin: const EdgeInsets.only(right: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: const Color(0xFFE9EEF6),
          border: isFirst
              ? Border.all(color: const Color(0xFF4A80F0), width: 2)
              : Border.all(color: const Color(0xFFE2E8F0), width: 1),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (photo.isNetwork)
              CachedNetworkImage(
                imageUrl: photo.networkUrl!,
                fit: BoxFit.cover,
                placeholder: (_, __) => const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: Color(0xFF4A80F0)),
                  ),
                ),
                errorWidget: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image_outlined, color: Color(0xFF94A3B8)),
                ),
              )
            else
              // frameBuilder: пока локальный файл декодируется в первый кадр —
              // честный спиннер вместо пустого прямоугольника.
              Image.file(
                photo.localFile!,
                fit: BoxFit.cover,
                frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                  if (wasSynchronouslyLoaded || frame != null) return child;
                  return const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Color(0xFF4A80F0)),
                    ),
                  );
                },
              ),
            if (isFirst)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4A80F0).withValues(alpha: 0.9),
                  ),
                  child: Text(
                    TranslationService.t('cover_label', lang),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              )
            else
              Positioned(
                top: 5,
                left: 5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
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
      ),
    );
  }
}
