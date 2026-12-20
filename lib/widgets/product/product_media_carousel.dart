import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:iqmarket/services/translation_service.dart';

class ProductMediaCarousel extends StatefulWidget {
  final List<String> images;
  final String? videoUrl;
  final VideoPlayerController? videoController;
  final bool isVideoInitialized;
  final bool isVideoPlaying;
  final bool isVideoLoading;
  final int? videoDurationSeconds;
  final VoidCallback onToggleVideo;
  final VoidCallback? onVideoSlideLeft;
  final void Function(int index, {bool autoplayVideo}) onOpenFullscreenMedia;
  final String? heroTag;
  final String lang;
  final bool isPreview;

  const ProductMediaCarousel({
    super.key,
    required this.images,
    this.videoUrl,
    this.videoController,
    required this.isVideoInitialized,
    required this.isVideoPlaying,
    this.isVideoLoading = false,
    this.videoDurationSeconds,
    required this.onToggleVideo,
    this.onVideoSlideLeft,
    required this.onOpenFullscreenMedia,
    this.heroTag,
    required this.lang,
    this.isPreview = false,
  });

  @override
  State<ProductMediaCarousel> createState() => _ProductMediaCarouselState();
}

class _ProductMediaCarouselState extends State<ProductMediaCarousel> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Widget _buildNoMediaPlaceholder() => Container(
        color: const Color(0xFFF1F5F9),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.image_not_supported_rounded, color: Colors.grey.shade400, size: 56),
              const SizedBox(height: 10),
              Text(
                TranslationService.t('no_media_placeholder', widget.lang),
                style: GoogleFonts.inter(
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildImage(String url, {BoxFit fit = BoxFit.cover, Color? backgroundColor}) {
    if (url.isEmpty || !url.startsWith('http')) {
      return Container(
        color: backgroundColor ?? Colors.grey[200],
        child: const Center(
          child: Icon(Icons.broken_image_rounded, size: 40, color: Colors.grey),
        ),
      );
    }

    return Container(
      color: backgroundColor ?? const Color(0xFFF1F5F9),
      width: double.infinity,
      height: double.infinity,
      child: CachedNetworkImage(
        imageUrl: url,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        placeholder: (context, url) => Container(
          color: backgroundColor ?? Colors.grey[200],
          child: const Center(
            child: CircularProgressIndicator(color: Color(0xFF2864E8), strokeWidth: 2),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          color: backgroundColor ?? Colors.grey[200],
          child: const Center(
            child: Icon(Icons.broken_image_rounded, size: 40, color: Colors.grey),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final hasVideo = widget.videoUrl != null && widget.videoUrl!.isNotEmpty;
    final int itemCount = images.length + (hasVideo ? 1 : 0);

    return ColoredBox(
      color: const Color(0xFFF1F5F9),
      child: Stack(
        fit: StackFit.expand,
        children: [
          itemCount == 0
              ? _buildNoMediaPlaceholder()
              : GestureDetector(
                    onTap: widget.isPreview
                        ? null
                        : () {
                            final isVideoSlide = hasVideo && _currentPage == images.length;
                            if (!isVideoSlide) {
                              widget.onOpenFullscreenMedia(_currentPage);
                            }
                          },
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (i) {
                        if (hasVideo && _currentPage == images.length && i != images.length) {
                          widget.onVideoSlideLeft?.call();
                        }
                        setState(() => _currentPage = i);
                      },
                      itemCount: itemCount,
                      itemBuilder: (context, index) {
                        if (hasVideo && index == images.length) {
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              GestureDetector(
                                onTap: widget.isPreview ? null : widget.onToggleVideo,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (widget.isVideoInitialized && widget.videoController != null)
                                      Container(
                                        color: Colors.black,
                                        child: SizedBox.expand(
                                          child: FittedBox(
                                            fit: BoxFit.contain,
                                            clipBehavior: Clip.hardEdge,
                                            child: SizedBox(
                                              width: widget.videoController!.value.size.width,
                                              height: widget.videoController!.value.size.height,
                                              child: VideoPlayer(widget.videoController!),
                                            ),
                                          ),
                                        ),
                                      )
                                    else ...[
                                      if (images.isNotEmpty)
                                        _buildImage(
                                          images.first,
                                          fit: BoxFit.contain,
                                          backgroundColor: Colors.black,
                                        )
                                      else
                                        Container(color: Colors.black),
                                      Container(color: Colors.black.withValues(alpha: 0.45)),
                                    ],
                                    if (widget.isVideoLoading)
                                      const Center(
                                        child: CircularProgressIndicator(
                                          color: Color(0xFF2864E8),
                                        ),
                                      )
                                    else if (!widget.isVideoPlaying)
                                      Center(
                                        child: Container(
                                          width: 70,
                                          height: 70,
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.55),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.35),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.play_arrow_rounded,
                                            color: Colors.white,
                                            size: 42,
                                          ),
                                        ),
                                      ),
                                    if (!widget.isVideoInitialized &&
                                        widget.videoDurationSeconds != null &&
                                        widget.videoDurationSeconds! > 0)
                                      Positioned(
                                        bottom: 16,
                                        left: 16,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.65),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.videocam_rounded, color: Colors.white, size: 14),
                                              const SizedBox(width: 5),
                                              Text(
                                                '${(widget.videoDurationSeconds! ~/ 60).toString().padLeft(1, '0')}:${(widget.videoDurationSeconds! % 60).toString().padLeft(2, '0')}',
                                                style: GoogleFonts.inter(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Positioned(
                                bottom: 16,
                                right: 16,
                                child: GestureDetector(
                                  onTap: widget.isPreview
                                      ? null
                                      : () => widget.onOpenFullscreenMedia(
                                            images.length,
                                            autoplayVideo: true,
                                          ),
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.6),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.3),
                                        width: 1.2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.2),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.fullscreen_rounded,
                                      color: Colors.white,
                                      size: 24,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }

                        final imageWidget = _buildImage(
                          images[index],
                          fit: BoxFit.contain,
                          backgroundColor: const Color(0xFFF1F5F9),
                        );

                        if (index == 0 && widget.heroTag != null) {
                          return Hero(
                            tag: widget.heroTag!,
                            child: imageWidget,
                          );
                        }

                        return imageWidget;
                      },
                    ),
                  ),
          if (itemCount > 1)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              bottom: 16,
              right: (hasVideo && _currentPage == images.length) ? 72 : 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_currentPage + 1}/$itemCount',
                  style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
