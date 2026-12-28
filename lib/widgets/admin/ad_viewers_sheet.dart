import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/ad_viewer_model.dart';
import 'package:iqmarket/screens/admin/admin_user_card_screen.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/services/translation_service.dart';

class AdViewersSheet extends StatefulWidget {
  final String targetId;
  final String title;
  final int views;
  final String authorId;
  final String emptySubtitleKey;
  final String lang;
  final Future<List<AdViewerRecord>> Function(String targetId)? viewersLoader;
  final Future<List<AdViewerRecord>> Function(String targetId) defaultLoader;
  final void Function(String uid)? onOpenUserCard;

  AdViewersSheet({
    super.key,
    required AdModel ad,
    required this.lang,
    this.viewersLoader,
    this.onOpenUserCard,
  })  : targetId = ad.id,
        title = ad.title,
        views = ad.views,
        authorId = ad.userId,
        emptySubtitleKey = 'views_empty_sub',
        defaultLoader = AdService.getAdViewers;

  AdViewersSheet.forDirectory({
    super.key,
    required DirectoryItemModel item,
    required this.lang,
    this.viewersLoader,
    this.onOpenUserCard,
  })  : targetId = item.id,
        title = item.title,
        views = item.views,
        authorId = item.authorId,
        emptySubtitleKey = 'dir_views_empty_sub',
        defaultLoader = DirectoryService.getItemViewers;

  static Future<void> show(
    BuildContext context, {
    required AdModel ad,
    required String lang,
    Future<List<AdViewerRecord>> Function(String adId)? viewersLoader,
    void Function(String uid)? onOpenUserCard,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AdViewersSheet(
        ad: ad,
        lang: lang,
        viewersLoader: viewersLoader,
        onOpenUserCard: onOpenUserCard,
      ),
    );
  }

  static Future<void> showForDirectory(
    BuildContext context, {
    required DirectoryItemModel item,
    required String lang,
    Future<List<AdViewerRecord>> Function(String itemId)? viewersLoader,
    void Function(String uid)? onOpenUserCard,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AdViewersSheet.forDirectory(
        item: item,
        lang: lang,
        viewersLoader: viewersLoader,
        onOpenUserCard: onOpenUserCard,
      ),
    );
  }

  @override
  State<AdViewersSheet> createState() => _AdViewersSheetState();
}

class _AdViewersSheetState extends State<AdViewersSheet> {
  bool _isLoading = true;
  Object? _error;
  List<AdViewerRecord> _viewers = const [];
  String _filter = 'all'; // 'all' | 'users' | 'guests'

  @override
  void initState() {
    super.initState();
    _loadViewers();
  }

  Future<void> _loadViewers() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final loader = widget.viewersLoader ?? widget.defaultLoader;
      final list = await loader(widget.targetId);
      if (!mounted) return;
      setState(() {
        _viewers = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _isLoading = false;
      });
    }
  }

  void _handleOpenUser(String uid) {
    final customHandler = widget.onOpenUserCard;
    if (customHandler != null) {
      customHandler(uid);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AdminUserCardScreen(uid: uid)),
    );
  }

  List<AdViewerRecord> get _registeredViewers =>
      _viewers.where((v) => !v.isGuest).toList();

  List<AdViewerRecord> get _guestViewers =>
      _viewers.where((v) => v.isGuest).toList();

  List<AdViewerRecord> get _filteredViewers {
    if (_filter == 'users') return _registeredViewers;
    if (_filter == 'guests') return _guestViewers;
    return _viewers;
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'П';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return '${parts.first.characters.first}${parts[1].characters.first}'
        .toUpperCase();
  }

  String _formatViewedAt(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final timeStr = '$hh:$mm';

    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      final today = widget.lang == 'Қазақша'
          ? 'Бүгін'
          : (widget.lang == 'Уйғурчә' ? 'Бүгүн' : 'Сегодня');
      return '$today, $timeStr';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (dt.year == yesterday.year &&
        dt.month == yesterday.month &&
        dt.day == yesterday.day) {
      return '${TranslationService.t('yesterday', widget.lang)}, $timeStr';
    }
    const months = [
      '',
      'янв',
      'фев',
      'мар',
      'апр',
      'мая',
      'июн',
      'июл',
      'авг',
      'сен',
      'окт',
      'ноя',
      'дек'
    ];
    return '${dt.day} ${months[dt.month]}, $timeStr';
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.82;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final registeredCount = _registeredViewers.length;
    final guestCount = _guestViewers.length;
    final totalCount = math.max(widget.views, _viewers.length);
    final unloggedCount = widget.views - _viewers.length;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD0D5DD),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.visibility_outlined,
                      color: Color(0xFF2864E8),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslationService.t('who_viewed_title', widget.lang),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF172033),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF667085),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF667085),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE4E9F2)),
            if (!_isLoading && _error == null) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: _statTile(
                        label: TranslationService.t(
                            'views_total_label', widget.lang),
                        value: '$totalCount',
                        color: const Color(0xFF2864E8),
                        bgColor: const Color(0xFFEFF6FF),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _statTile(
                        label: TranslationService.t(
                            'views_users_label', widget.lang),
                        value: '$registeredCount',
                        color: const Color(0xFF16A879),
                        bgColor: const Color(0xFFECFDF5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _statTile(
                        label: TranslationService.t(
                            'views_guests_label', widget.lang),
                        value: '$guestCount',
                        color: const Color(0xFF667085),
                        bgColor: const Color(0xFFF1F5F9),
                      ),
                    ),
                  ],
                ),
              ),
              if (unloggedCount > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE4E9F2)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 14,
                            color: Color(0xFF667085),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            TranslationService.t(
                                    'views_unlogged_note', widget.lang)
                                .replaceAll('{count}', '$unloggedCount'),
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF667085),
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_viewers.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _filterPill(
                          id: 'all',
                          label:
                              '${TranslationService.t('all', widget.lang)} (${_viewers.length})',
                        ),
                        _filterPill(
                          id: 'users',
                          label:
                              '${TranslationService.t('views_users_label', widget.lang)} ($registeredCount)',
                        ),
                        _filterPill(
                          id: 'guests',
                          label:
                              '${TranslationService.t('views_guests_label', widget.lang)} ($guestCount)',
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            Flexible(
              child: _buildBody(bottomPadding),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statTile({
    required String label,
    required String value,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF475467),
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterPill({required String id, required String label}) {
    final isSelected = _filter == id;
    return GestureDetector(
      key: ValueKey('ad_viewers_filter_$id'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_filter != id) {
          setState(() => _filter = id);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2864E8) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color:
                isSelected ? const Color(0xFF2864E8) : const Color(0xFFE4E9F2),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF344054),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(double bottomPadding) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFF2864E8)),
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFEF4444),
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              TranslationService.t('views_load_error', widget.lang),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF172033),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _loadViewers,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                TranslationService.t('try_again', widget.lang),
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    final items = _filteredViewers;
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.visibility_off_outlined,
              color: Color(0xFF94A3B8),
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              TranslationService.t('views_empty_title', widget.lang),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF172033),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              TranslationService.t(widget.emptySubtitleKey, widget.lang),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: const Color(0xFF667085),
                height: 1.35,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + bottomPadding),
      itemCount: items.length,
      separatorBuilder: (_, __) =>
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
      itemBuilder: (context, index) {
        final viewer = items[index];
        return viewer.isGuest
            ? _buildGuestTile(viewer)
            : _buildUserTile(viewer);
      },
    );
  }

  Widget _buildUserTile(AdViewerRecord viewer) {
    final name = viewer.displayName.isNotEmpty
        ? viewer.displayName
        : 'Пользователь';
    final isAuthor = widget.authorId.isNotEmpty &&
        widget.authorId != 'system' &&
        viewer.userId == widget.authorId;
    final isAdminUser = viewer.accountType == 'admin';
    final contactSubtitle =
        viewer.phone.isNotEmpty ? viewer.phone : viewer.email;
    final timeText = _formatViewedAt(viewer.viewedAt);

    return InkWell(
      key: ValueKey('ad_viewer_user_${viewer.userId}'),
      onTap: () => _handleOpenUser(viewer.userId!),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            _buildUserAvatar(viewer.photoUrl, name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF172033),
                          ),
                        ),
                      ),
                      if (isAuthor) ...[
                        const SizedBox(width: 6),
                        _badge(
                          label: TranslationService.t(
                              'views_author_badge', widget.lang),
                          bgColor: const Color(0xFFFEF3C7),
                          textColor: const Color(0xFFB45309),
                        ),
                      ],
                      if (isAdminUser) ...[
                        const SizedBox(width: 6),
                        _badge(
                          label: TranslationService.t(
                              'views_admin_badge', widget.lang),
                          bgColor: const Color(0xFFEEF2FF),
                          textColor: const Color(0xFF4338CA),
                        ),
                      ],
                    ],
                  ),
                  if (contactSubtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      contactSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF667085),
                      ),
                    ),
                  ],
                  if (timeText.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      timeText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFF94A3B8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF94A3B8),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuestTile(AdViewerRecord viewer) {
    final deviceLabel = TranslationService.t('views_device_label', widget.lang);
    final rawId = viewer.viewerId ?? '';
    final suffix = rawId.length >= 4 ? rawId.substring(rawId.length - 4) : '';
    final subtitle = suffix.isNotEmpty ? '$deviceLabel • ••••$suffix' : '';
    final timeText = _formatViewedAt(viewer.viewedAt);

    return Padding(
      key: ValueKey('ad_viewer_guest_${viewer.logId}'),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 20,
            backgroundColor: Color(0xFFF1F5F9),
            child: Icon(
              Icons.person_outline_rounded,
              color: Color(0xFF667085),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  TranslationService.t('views_guest_user', widget.lang),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF344054),
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF667085),
                    ),
                  ),
                ],
                if (timeText.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    timeText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF94A3B8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserAvatar(String photoUrl, String name) {
    final fallback = CircleAvatar(
      radius: 20,
      backgroundColor: const Color(0xFFEFF6FF),
      child: Text(
        _initials(name),
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF2864E8),
        ),
      ),
    );

    if (!photoUrl.startsWith('http')) {
      return fallback;
    }

    return SizedBox(
      width: 40,
      height: 40,
      child: ClipOval(
        child: CachedNetworkImage(
          imageUrl: photoUrl,
          fit: BoxFit.cover,
          memCacheWidth: 120,
          placeholder: (_, __) => fallback,
          errorWidget: (_, __, ___) => fallback,
        ),
      ),
    );
  }

  Widget _badge({
    required String label,
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}
