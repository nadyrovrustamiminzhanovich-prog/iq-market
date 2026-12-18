import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Универсальный источник фото для полноэкранного просмотрщика справочника.
class DirectoryPhotoSource {
  final String? url;
  final File? file;

  const DirectoryPhotoSource.url(this.url) : file = null;
  const DirectoryPhotoSource.file(this.file) : url = null;

  bool get isValid => (url != null && url!.trim().isNotEmpty) || file != null;
}

/// Полноэкранный просмотрщик фотографий справочника (обложки, блюда, превью).
///
/// Для одиночного фото включается `InteractiveViewer` (pinch-to-zoom и pan).
/// Для нескольких фото используется `PageView.builder` без `InteractiveViewer`
/// внутри, чтобы горизонтальный свайп гарантированно не перехватывался
/// scale-распознавателем.
class DirectoryPhotoViewer extends StatefulWidget {
  final List<DirectoryPhotoSource> sources;
  final int initialIndex;
  final String? title;
  final String? subtitle;

  const DirectoryPhotoViewer({
    super.key,
    required this.sources,
    this.initialIndex = 0,
    this.title,
    this.subtitle,
  });

  static Future<void> openUrls(
    BuildContext context,
    List<String> urls, {
    int initialIndex = 0,
    String? title,
    String? subtitle,
  }) {
    final cleaned = urls
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map(DirectoryPhotoSource.url)
        .toList();
    if (cleaned.isEmpty) return Future.value();
    return openSources(
      context,
      cleaned,
      initialIndex: initialIndex,
      title: title,
      subtitle: subtitle,
    );
  }

  static Future<void> openSources(
    BuildContext context,
    List<DirectoryPhotoSource> sources, {
    int initialIndex = 0,
    String? title,
    String? subtitle,
  }) {
    final valid = sources.where((s) => s.isValid).toList();
    if (valid.isEmpty) return Future.value();
    final safeIndex = initialIndex.clamp(0, valid.length - 1);
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => DirectoryPhotoViewer(
          sources: valid,
          initialIndex: safeIndex,
          title: title,
          subtitle: subtitle,
        ),
      ),
    );
  }

  @override
  State<DirectoryPhotoViewer> createState() => _DirectoryPhotoViewerState();
}

class _DirectoryPhotoViewerState extends State<DirectoryPhotoViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(
      0,
      widget.sources.isEmpty ? 0 : widget.sources.length - 1,
    );
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Widget _buildImage(DirectoryPhotoSource src) {
    if (src.file != null) {
      return Image.file(
        src.file!,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Icon(
          Icons.broken_image_outlined,
          color: Colors.white54,
          size: 56,
        ),
      );
    }
    return CachedNetworkImage(
      imageUrl: src.url!,
      fit: BoxFit.contain,
      placeholder: (_, __) => const Center(
        child: CircularProgressIndicator(color: Colors.white70),
      ),
      errorWidget: (_, __, ___) => const Icon(
        Icons.broken_image_outlined,
        color: Colors.white54,
        size: 56,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final hasFooter =
        (widget.title != null && widget.title!.trim().isNotEmpty) ||
            (widget.subtitle != null && widget.subtitle!.trim().isNotEmpty);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.sources.length == 1)
            InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: Center(child: _buildImage(widget.sources.first)),
            )
          else
            PageView.builder(
              controller: _pageController,
              itemCount: widget.sources.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (_, index) =>
                  Center(child: _buildImage(widget.sources[index])),
            ),
          Positioned(
            top: topPad + 10,
            left: 16,
            child: CircleAvatar(
              backgroundColor: Colors.black.withValues(alpha: 0.55),
              radius: 22,
              child: IconButton(
                tooltip: 'Закрыть',
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
          if (widget.sources.length > 1)
            Positioned(
              top: topPad + 16,
              right: 16,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${_currentIndex + 1}/${widget.sources.length}',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          if (hasFooter)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  padding: EdgeInsets.fromLTRB(20, 28, 20, bottomPad + 18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.72),
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.title != null &&
                          widget.title!.trim().isNotEmpty)
                        Text(
                          widget.title!.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      if (widget.subtitle != null &&
                          widget.subtitle!.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          widget.subtitle!.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: Colors.white70,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
