import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Универсальный миниатюрный просмотрщик фото с горизонтальным свайпом
/// (`PageView.builder`) в стиле `ProductCard`.
///
/// - 0 фото: показывает `fallback` без `PageView`.
/// - 1 фото: показывает `CachedNetworkImage` без накладных расходов `PageView`.
/// - 2+ фото: горизонтальный свайп, мягкий нижний градиент, компактные точки
///   и (опционально) живой счётчик `X/N`.
class DirectorySwipeablePhotoBox extends StatefulWidget {
  final List<String> photos;
  final Widget fallback;
  final Widget? placeholder;
  final BorderRadius borderRadius;
  final void Function(int currentIndex)? onTap;
  final bool showDots;
  final bool showCounterBadge;
  final Alignment dotsAlignment;
  final EdgeInsets dotsPadding;

  const DirectorySwipeablePhotoBox({
    super.key,
    required this.photos,
    required this.fallback,
    this.placeholder,
    this.borderRadius = BorderRadius.zero,
    this.onTap,
    this.showDots = true,
    this.showCounterBadge = false,
    this.dotsAlignment = Alignment.bottomCenter,
    this.dotsPadding = const EdgeInsets.fromLTRB(6, 0, 6, 5),
  });

  @override
  State<DirectorySwipeablePhotoBox> createState() =>
      _DirectorySwipeablePhotoBoxState();
}

class _DirectorySwipeablePhotoBoxState
    extends State<DirectorySwipeablePhotoBox> {
  PageController? _pageCtrl;
  int _currentPage = 0;

  List<String> get _cleanPhotos => widget.photos
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    if (_cleanPhotos.length > 1) {
      _pageCtrl = PageController();
    }
  }

  @override
  void didUpdateWidget(covariant DirectorySwipeablePhotoBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    final count = _cleanPhotos.length;
    if (count > 1) {
      _pageCtrl ??= PageController();
      if (_currentPage >= count) {
        _currentPage = count - 1;
        if (_pageCtrl!.hasClients) {
          _pageCtrl!.jumpToPage(_currentPage);
        }
      }
    } else {
      _currentPage = 0;
    }
  }

  @override
  void dispose() {
    _pageCtrl?.dispose();
    super.dispose();
  }

  Widget _buildImage(String url) {
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (_, __) => widget.placeholder ?? widget.fallback,
      errorWidget: (_, __, ___) => widget.fallback,
    );
  }

  Widget _buildDots(int total) {
    const int maxVisible = 5;
    int start = 0;
    int count = total;
    if (total > maxVisible) {
      count = maxVisible;
      start = (_currentPage - (maxVisible ~/ 2)).clamp(0, total - maxVisible);
    }

    return IgnorePointer(
      child: Align(
        alignment: widget.dotsAlignment,
        child: Padding(
          padding: widget.dotsPadding,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(count, (offset) {
              final idx = start + offset;
              final isSelected = _currentPage == idx;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: isSelected ? 8 : 4,
                height: 4,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.92)
                      : Colors.white.withValues(alpha: 0.45),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clean = _cleanPhotos;
    if (clean.isEmpty) {
      return ClipRRect(
        borderRadius: widget.borderRadius,
        child: widget.fallback,
      );
    }

    if (clean.length == 1) {
      final img = _buildImage(clean.first);
      return ClipRRect(
        borderRadius: widget.borderRadius,
        child: widget.onTap != null
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onTap!(0),
                child: img,
              )
            : img,
      );
    }

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap != null
                ? () => widget.onTap!(_currentPage)
                : null,
            child: PageView.builder(
              controller: _pageCtrl,
              itemCount: clean.length,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (p) => setState(() => _currentPage = p),
              itemBuilder: (_, i) => _buildImage(clean[i]),
            ),
          ),
          if (widget.showDots || widget.showCounterBadge)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 24,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.34),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (widget.showDots) _buildDots(clean.length),
          if (widget.showCounterBadge)
            Positioned(
              bottom: 6,
              right: 6,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${_currentPage + 1}/${clean.length}',
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
