import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:iqmarket/widgets/admin/ad_viewers_sheet.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/providers/app_config_provider.dart';

class AdminDirectoryScreen extends StatefulWidget {
  const AdminDirectoryScreen({super.key});

  @override
  State<AdminDirectoryScreen> createState() => _AdminDirectoryScreenState();
}

class _AdminDirectoryScreenState extends State<AdminDirectoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _loading = true;
  String? _error;
  List<DirectoryItemModel> _pending = [];
  List<DirectoryItemModel> _approved = [];
  List<DirectoryItemModel> _rejected = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await DirectoryService.getAdminItems();
      if (!mounted) return;
      setState(() {
        _pending = all.where((e) => e.status == 'pending').toList();
        _approved = all.where((e) => e.status == 'approved').toList();
        _rejected = all.where((e) => e.status == 'rejected').toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _approve(DirectoryItemModel item) async {
    try {
      await DirectoryService.approveItem(item);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('«${item.title}» одобрено и опубликовано ✅'),
          backgroundColor: const Color(0xFF16A879),
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _reject(DirectoryItemModel item) async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Отклонить заявку'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Укажите причину (например: неверный номер или дубликат)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: const Text('Отклонить'),
          ),
        ],
      ),
    );
    if (reason == null) return;
    try {
      await DirectoryService.rejectItem(item, reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('«${item.title}» отклонено'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _delete(DirectoryItemModel item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить запись?'),
        content: Text('Удалить «${item.title}» из справочника навсегда?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await DirectoryService.deleteItem(item.id);
    if (mounted) _loadAll();
  }

  String _last10Digits(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) return digits.substring(digits.length - 10);
    return digits;
  }

  bool _matchesItemPhone(UserModel user, DirectoryItemModel item) {
    final itemPhones = [
      _last10Digits(item.phone),
      _last10Digits(item.whatsapp),
    ].where((d) => d.length == 10).toSet();
    if (itemPhones.isEmpty) return false;
    final userPhones = [
      _last10Digits(user.phone),
      _last10Digits(user.verifiedPhone),
    ].where((d) => d.length == 10);
    return userPhones.any(itemPhones.contains);
  }

  Future<void> _openTransferSheet(DirectoryItemModel item) async {
    final searchCtrl = TextEditingController();
    final futureUsers = FirebaseFirestore.instance.collection('users').get();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final sheetHeight = MediaQuery.of(sheetCtx).size.height * 0.82;
          return SizedBox(
            height: sheetHeight,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                MediaQuery.of(sheetCtx).viewInsets.bottom + 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Передать владельцу',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '«${item.title}»',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2864E8),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'После передачи у клиента откроется чат в приложении, а владелец сможет редактировать карточку (любые правки придут к вам на проверку).',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF667085),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setSheetState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Поиск по имени, телефону, Telegram или UID...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                searchCtrl.clear();
                                setSheetState(() {});
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      future: futureUsers,
                      builder: (ctx, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        if (snap.hasError) {
                          return Center(
                            child: Text('Ошибка загрузки: ${snap.error}'),
                          );
                        }
                        final allUsers = (snap.data?.docs ?? [])
                            .map((d) => UserModel.fromMap(d.data(), d.id))
                            .toList();

                        allUsers.sort((a, b) {
                          final aMatch = _matchesItemPhone(a, item);
                          final bMatch = _matchesItemPhone(b, item);
                          if (aMatch != bMatch) return aMatch ? -1 : 1;
                          return b.effectiveRegistrationDate
                              .compareTo(a.effectiveRegistrationDate);
                        });

                        final q = searchCtrl.text.trim().toLowerCase();
                        final qDigits = q.replaceAll(RegExp(r'\D'), '');
                        final filtered = allUsers.where((u) {
                          if (q.isEmpty) return true;
                          final hay = [
                            u.name,
                            u.phone,
                            u.verifiedPhone,
                            u.email,
                            u.telegramUsername,
                            u.displayContact,
                            u.uid,
                          ].join(' ').toLowerCase();
                          if (hay.contains(q)) return true;
                          if (qDigits.length >= 4) {
                            final uDigits = '${u.phone}${u.verifiedPhone}'
                                .replaceAll(RegExp(r'\D'), '');
                            if (uDigits.contains(qDigits)) return true;
                          }
                          return false;
                        }).toList();

                        if (filtered.isEmpty) {
                          return Center(
                            child: Text(
                              'Пользователи не найдены',
                              style: GoogleFonts.inter(
                                  color: const Color(0xFF94A3B8)),
                            ),
                          );
                        }

                        return ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(
                              height: 1, color: Color(0xFFF1F5F9)),
                          itemBuilder: (ctx, i) {
                            final u = filtered[i];
                            final isCurrent = u.uid == item.authorId;
                            final isPhoneMatch = _matchesItemPhone(u, item);
                            final isBanned = u.status == 'banned';
                            final displayName =
                                u.name.isNotEmpty ? u.name : 'Без имени';
                            final contact = u.displayContact.isNotEmpty
                                ? u.displayContact
                                : u.uid;

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 4),
                              leading: CircleAvatar(
                                backgroundColor: isPhoneMatch
                                    ? const Color(0xFFEAF8F3)
                                    : const Color(0xFFEEF3FD),
                                child: Text(
                                  displayName[0].toUpperCase(),
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w700,
                                    color: isPhoneMatch
                                        ? const Color(0xFF16A879)
                                        : const Color(0xFF2864E8),
                                  ),
                                ),
                              ),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  if (isCurrent)
                                    _miniBadge(
                                      'Текущий',
                                      const Color(0xFFEEF3FD),
                                      const Color(0xFF2864E8),
                                    )
                                  else if (isBanned)
                                    _miniBadge(
                                      'Заблокирован',
                                      const Color(0xFFFEE2E2),
                                      const Color(0xFFB91C1C),
                                    )
                                  else if (isPhoneMatch)
                                    _miniBadge(
                                      'Совпадает номер',
                                      const Color(0xFFEAF8F3),
                                      const Color(0xFF16A879),
                                    ),
                                ],
                              ),
                              subtitle: Text(
                                contact,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFF667085),
                                ),
                              ),
                              trailing: (isCurrent || isBanned)
                                  ? null
                                  : const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 15,
                                      color: Color(0xFF94A3B8),
                                    ),
                              onTap: (isCurrent || isBanned)
                                  ? null
                                  : () => _confirmAndTransfer(
                                        sheetCtx: sheetCtx,
                                        item: item,
                                        newOwner: u,
                                      ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    searchCtrl.dispose();
  }

  Widget _miniBadge(String label, Color bg, Color fg) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Future<void> _confirmAndTransfer({
    required BuildContext sheetCtx,
    required DirectoryItemModel item,
    required UserModel newOwner,
  }) async {
    final ownerName =
        newOwner.name.isNotEmpty ? newOwner.name : 'Пользователь';
    final ok = await showDialog<bool>(
      context: sheetCtx,
      builder: (dCtx) => AlertDialog(
        title: const Text('Передать карточку?'),
        content: Text(
          'Передать «${item.title}» пользователю $ownerName (${newOwner.displayContact.isNotEmpty ? newOwner.displayContact : newOwner.uid})?\n\nЧат в приложении включится автоматически, а новый владелец сможет редактировать карточку.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2864E8),
              foregroundColor: Colors.white,
            ),
            child: const Text('Передать'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await DirectoryService.transferOwnership(
        item: item,
        newOwnerUid: newOwner.uid,
        newOwnerName: ownerName,
      );
      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
      if (!mounted) return;
      _loadAll();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Карточка «${item.title}» передана: $ownerName (чат включён) ✅',
          ),
          backgroundColor: const Color(0xFF16A879),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка передачи: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<AppConfigProvider>(context).language;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Справочник города',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0F172A)),
            onPressed: _loadAll,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF2864E8),
          unselectedLabelColor: const Color(0xFF667085),
          indicatorColor: const Color(0xFF2864E8),
          tabs: [
            Tab(text: 'Проверка (${_pending.length})'),
            Tab(text: 'Активные (${_approved.length})'),
            Tab(text: 'Откл. (${_rejected.length})'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final added = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (_) => const DirectorySubmitScreen(isAdminMode: true),
            ),
          );
          if (added == true) _loadAll();
        },
        backgroundColor: const Color(0xFF2864E8),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'Добавить',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Ошибка: $_error'),
                      TextButton(
                        onPressed: _loadAll,
                        child: const Text('Повторить'),
                      ),
                    ],
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildList(_pending, lang, isPendingTab: true),
                    _buildList(_approved, lang),
                    _buildList(_rejected, lang),
                  ],
                ),
    );
  }

  Widget _buildList(
    List<DirectoryItemModel> items,
    String lang, {
    bool isPendingTab = false,
  }) {
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(
          children: [
            SizedBox(
              height: 360,
              child: Center(
                child: Text(
                  'Список пуст',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    color: const Color(0xFF94A3B8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = items[index];
          return InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DirectoryDetailScreen(item: item),
                ),
              );
              if (mounted) _loadAll();
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: item.section.gradientColors.first,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${item.section.flatTitle(lang)} • ${item.subCategory}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: item.section.accentColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Передать владельцу',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.swap_horiz_rounded,
                          size: 20,
                          color: Color(0xFF2864E8),
                        ),
                        onPressed: () => _openTransferSheet(item),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.edit_outlined, size: 19),
                        onPressed: () async {
                          final changed = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DirectorySubmitScreen(
                                isAdminMode: true,
                                existingItem: item,
                              ),
                            ),
                          );
                          if (changed == true) _loadAll();
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 19, color: Colors.redAccent),
                        onPressed: () => _delete(item),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.title,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.city}${item.address.isNotEmpty ? ' • ${item.address}' : ''} • ${item.phone}',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: const Color(0xFF667085),
                    ),
                  ),
                  if (item.authorName.isNotEmpty ||
                      !item.id.startsWith('default_')) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${item.authorName.isNotEmpty ? 'Владелец: ${item.authorName}' : ''}${item.section == DirectorySection.cafe ? ' • Меню: ${item.menuItems.length} поз.' : item.section == DirectorySection.flowers ? ' • Каталог: ${item.menuItems.length} поз.' : ((item.section == DirectorySection.hotSprings || item.section == DirectorySection.hotels) ? ' • Прайс: ${item.menuItems.length} поз.' : '')}${DirectoryItemModel.directoryChatEnabled && !item.id.startsWith('default_') ? (item.allowChat ? ' • Чат вкл' : ' • Чат выкл') : ''}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: DirectoryItemModel.directoryChatEnabled &&
                                item.allowChat
                            ? const Color(0xFF16A879)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                  if (!item.id.startsWith('default_')) ...[
                    const SizedBox(height: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => AdViewersSheet.showForDirectory(
                        context,
                        item: item,
                        lang: lang,
                      ),
                      child: Container(
                        key: ValueKey('admin_directory_views_${item.id}'),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.visibility_outlined,
                              size: 13.5,
                              color: Color(0xFF2864E8),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Просмотры: ${item.views}',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF2864E8),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 13.5,
                              color: Color(0xFF2864E8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (isPendingTab) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _reject(item),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                              side: const BorderSide(color: Colors.redAccent),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Отклонить'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => _approve(item),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16A879),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Одобрить'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
