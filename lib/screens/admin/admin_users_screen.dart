import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:iqmarket/screens/admin/admin_user_card_screen.dart';

class AdminUsersScreen extends StatefulWidget {
  final String? initialSearchQuery;
  final String initialFilter; // 'all' | 'new7d' | 'online' | 'verified' | 'admin' | 'banned'

  const AdminUsersScreen({
    super.key,
    this.initialSearchQuery,
    this.initialFilter = 'all',
  });

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  late String _selectedFilter;
  String _sortMode = 'newest'; // 'newest' | 'oldest' | 'active' | 'rating'

  @override
  void initState() {
    super.initState();
    _selectedFilter = widget.initialFilter;
    final initialQuery = widget.initialSearchQuery?.trim();
    if (initialQuery != null && initialQuery.isNotEmpty) {
      _searchQuery = initialQuery;
      _searchController.text = initialQuery;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isSameDay(DateTime a, DateTime b) {
    final al = a.toLocal();
    final bl = b.toLocal();
    return al.year == bl.year && al.month == bl.month && al.day == bl.day;
  }

  String _formatRegDate(UserModel user) {
    if (!user.hasRegistrationDate) return 'Рег: дата не указана';
    final dt = user.registrationDate.toLocal();
    final now = DateTime.now();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (_isSameDay(dt, now)) {
      return 'Рег: сегодня, $hh:$mm';
    }
    if (_isSameDay(dt, now.subtract(const Duration(days: 1)))) {
      return 'Рег: вчера, $hh:$mm';
    }
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return 'Рег: $d.$m.${dt.year} $hh:$mm';
  }

  String _formatLastActive(UserModel user) {
    if (!user.hasLastActive) return 'Активность неизвестна';
    if (user.isOnline) return 'Онлайн сейчас';
    final diff = DateTime.now().difference(user.lastActive.toLocal());
    if (diff.isNegative) return 'Онлайн сейчас';
    if (diff.inMinutes < 60) return 'Был ${diff.inMinutes} мин назад';
    if (diff.inHours < 24) return 'Был ${diff.inHours} ч назад';
    if (diff.inDays < 30) return 'Был ${diff.inDays} дн назад';
    final dt = user.lastActive.toLocal();
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return 'Был $d.$m.${dt.year}';
  }

  bool _isRegisteredWithin(UserModel user, Duration window) {
    if (!user.hasRegistrationDate) return false;
    final diff = DateTime.now().difference(user.registrationDate.toLocal());
    return !diff.isNegative && diff <= window;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF0F172A), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'ПОЛЬЗОВАТЕЛИ',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w900,
            fontSize: 16,
            letterSpacing: 0.5,
            color: const Color(0xFF0F172A),
          ),
        ),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            icon: Icon(PhosphorIcons.arrowsDownUp(PhosphorIconsStyle.bold), color: const Color(0xFF0F172A), size: 20),
            tooltip: 'Сортировка',
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            onSelected: (value) => setState(() => _sortMode = value),
            itemBuilder: (context) => [
              _buildSortMenuItem('newest', 'Новые сначала (по регистрации)'),
              _buildSortMenuItem('oldest', 'Старые сначала (по регистрации)'),
              _buildSortMenuItem('active', 'По последней активности'),
              _buildSortMenuItem('rating', 'По рейтингу'),
            ],
          ),
        ],
      ),
      body: StreamBuilder<List<UserModel>>(
        stream: UserService.getAllUsersStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final users = snapshot.data ?? [];
          final now = DateTime.now();

          final int total = users.length;
          final int onlineCount = users.where((u) => u.isOnline).length;
          final int newTodayCount = users
              .where((u) => u.hasRegistrationDate && _isSameDay(u.registrationDate, now))
              .length;
          final int newWeekCount = users
              .where((u) => _isRegisteredWithin(u, const Duration(days: 7)))
              .length;
          final int verifiedCount = users.where((u) => u.isVerified).length;
          final int adminCount = users.where((u) => u.accountType == 'admin').length;
          final int bannedCount = users.where((u) => u.status == 'banned').length;

          final query = _searchQuery.trim().toLowerCase();
          final filteredUsers = users.where((u) {
            switch (_selectedFilter) {
              case 'new7d':
                if (!_isRegisteredWithin(u, const Duration(days: 7))) return false;
                break;
              case 'online':
                if (!u.isOnline) return false;
                break;
              case 'verified':
                if (!u.isVerified) return false;
                break;
              case 'admin':
                if (u.accountType != 'admin') return false;
                break;
              case 'banned':
                if (u.status != 'banned') return false;
                break;
            }
            if (query.isEmpty) return true;
            return u.name.toLowerCase().contains(query) ||
                u.email.toLowerCase().contains(query) ||
                u.phone.toLowerCase().contains(query) ||
                u.verifiedPhone.toLowerCase().contains(query) ||
                u.telegramUsername.toLowerCase().contains(query) ||
                u.location.toLowerCase().contains(query) ||
                u.accountType.toLowerCase().contains(query) ||
                u.uid.toLowerCase().contains(query);
          }).toList();

          switch (_sortMode) {
            case 'oldest':
              filteredUsers.sort(
                (a, b) => a.effectiveRegistrationDate.compareTo(b.effectiveRegistrationDate),
              );
              break;
            case 'active':
              filteredUsers.sort(
                (a, b) => b.effectiveLastActive.compareTo(a.effectiveLastActive),
              );
              break;
            case 'rating':
              filteredUsers.sort((a, b) {
                final r = b.rating.compareTo(a.rating);
                return r != 0 ? r : b.reviewsCount.compareTo(a.reviewsCount);
              });
              break;
            case 'newest':
            default:
              filteredUsers.sort(
                (a, b) => b.effectiveRegistrationDate.compareTo(a.effectiveRegistrationDate),
              );
              break;
          }

          return Column(
            children: [
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _summaryPill('Всего', '$total', const Color(0xFF4A80F0)),
                        const SizedBox(width: 8),
                        _summaryPill('Онлайн', '$onlineCount', const Color(0xFF10B981), showDot: true),
                        const SizedBox(width: 8),
                        _summaryPill('Сегодня', '+$newTodayCount', const Color(0xFF6366F1)),
                        const SizedBox(width: 8),
                        _summaryPill('В бане', '$bannedCount', Colors.redAccent),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF0F172A)),
                      decoration: InputDecoration(
                        hintText: 'Поиск по имени, телефону, Telegram, городу или ID...',
                        hintStyle: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey[400]),
                        prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18, color: Colors.grey[500]),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _filterChip('all', 'Все ($total)'),
                          _filterChip('new7d', 'Новые 7д ($newWeekCount)'),
                          _filterChip('online', 'Онлайн ($onlineCount)'),
                          _filterChip('verified', 'Верифиц. ($verifiedCount)'),
                          _filterChip('admin', 'Админы ($adminCount)'),
                          _filterChip('banned', 'В бане ($bannedCount)'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filteredUsers.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                        itemCount: filteredUsers.length,
                        itemBuilder: (context, index) => _buildUserCard(
                          filteredUsers[index],
                          index + 1,
                          colorScheme,
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  PopupMenuItem<String> _buildSortMenuItem(String value, String label) {
    final bool selected = _sortMode == value;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(
            selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 18,
            color: selected ? const Color(0xFF4A80F0) : Colors.grey[400],
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryPill(String label, String value, Color color, {bool showDot = false}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.18)),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showDot) ...[
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final bool selected = _selectedFilter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilter = key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 9,
          fontWeight: FontWeight.w900,
          color: color,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _buildUserCard(UserModel user, int position, ColorScheme colorScheme) {
    final bool isAdmin = user.accountType == 'admin';
    final bool isBanned = user.status == 'banned';
    final bool isNew = _isRegisteredWithin(user, const Duration(hours: 24));
    final bool hasHttpPhoto =
        user.photoUrl.startsWith('http://') || user.photoUrl.startsWith('https://');
    final String contact = user.displayContact.isNotEmpty
        ? user.displayContact
        : 'Контакт не указан';
    final String shortUid = user.uid.length >= 8 ? user.uid.substring(0, 8) : user.uid;
    final String initial = user.name.trim().isNotEmpty
        ? user.name.trim()[0].toUpperCase()
        : 'U';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isBanned
              ? Colors.redAccent.withValues(alpha: 0.35)
              : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AdminUserCardScreen(uid: user.uid)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: const Color(0xFFE2E8F0),
                        backgroundImage: hasHttpPhoto ? CachedNetworkImageProvider(user.photoUrl) : null,
                        child: !hasHttpPhoto
                            ? Text(
                                initial,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  color: const Color(0xFF475569),
                                ),
                              )
                            : null,
                      ),
                      if (user.isOnline)
                        Positioned(
                          right: -1,
                          bottom: -1,
                          child: Container(
                            width: 13,
                            height: 13,
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '#$position',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            if (user.isVerified) ...[
                              const SizedBox(width: 4),
                              Icon(
                                PhosphorIcons.sealCheck(PhosphorIconsStyle.fill),
                                size: 16,
                                color: const Color(0xFF4A80F0),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (isNew) _badge('NEW', const Color(0xFF10B981)),
                            if (isAdmin) _badge('ADMIN', const Color(0xFF6366F1)),
                            if (isBanned) _badge('БАН', Colors.redAccent),
                            if (user.isTelegramVerified) _badge('TG', const Color(0xFF0EA5E9)),
                            if (user.postingRestricted) _badge('ОГР.', Colors.orange),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$contact • ${user.location} • ★ ${user.rating.toStringAsFixed(1)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildUserMenu(user, isAdmin, isBanned),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Icon(PhosphorIcons.calendarBlank(), size: 13, color: const Color(0xFF64748B)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _formatRegDate(user),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF334155),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatLastActive(user),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: user.isOnline ? const Color(0xFF10B981) : const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: user.uid));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('ID скопирован!'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              shortUid,
                              style: GoogleFonts.firaCode(
                                fontSize: 10,
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(PhosphorIcons.copy(), size: 11, color: colorScheme.primary),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserMenu(UserModel user, bool isAdmin, bool isBanned) {
    return PopupMenuButton<String>(
      icon: Icon(PhosphorIcons.dotsThreeVertical(), color: Colors.grey[600]),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (action) async {
        switch (action) {
          case 'open':
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => AdminUserCardScreen(uid: user.uid)),
            );
            break;
          case 'admin':
            try {
              await UserService.toggleUserAdmin(user.uid, !isAdmin);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(isAdmin ? 'Администратор снят' : 'Администратор назначен'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Ошибка изменения роли: $e'),
                    backgroundColor: Colors.redAccent,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }
            break;
          case 'verify':
            try {
              await UserService.toggleUserVerification(user.uid, !user.isVerified);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      user.isVerified ? 'Верификация снята' : 'Пользователь верифицирован',
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Ошибка верификации: $e'),
                    backgroundColor: Colors.redAccent,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }
            break;
          case 'ban':
            if (!isBanned) {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  title: Text('Заблокировать пользователя?', style: GoogleFonts.inter(fontWeight: FontWeight.w900)),
                  content: Text('Аккаунт «${user.name}» будет заблокирован.'),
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
                      child: const Text('Заблокировать'),
                    ),
                  ],
                ),
              );
              if (confirm != true) return;
            }
            try {
              await UserService.toggleUserBan(user.uid, !isBanned);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(isBanned ? 'Пользователь разблокирован' : 'Пользователь заблокирован'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Ошибка блокировки: $e'),
                    backgroundColor: Colors.redAccent,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }
            break;
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'open',
          child: Row(
            children: [
              Icon(PhosphorIcons.identificationCard(), size: 20, color: const Color(0xFF4A80F0)),
              const SizedBox(width: 12),
              const Text('Открыть карточку'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'admin',
          child: Row(
            children: [
              Icon(isAdmin ? PhosphorIcons.userMinus() : PhosphorIcons.userPlus(), size: 20),
              const SizedBox(width: 12),
              Text(isAdmin ? 'Снять админа' : 'Сделать админом'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'verify',
          child: Row(
            children: [
              Icon(PhosphorIcons.sealCheck(), size: 20, color: Colors.blue),
              const SizedBox(width: 12),
              Text(user.isVerified ? 'Снять галочку' : 'Подтвердить'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'ban',
          child: Row(
            children: [
              Icon(
                isBanned ? PhosphorIcons.lockOpen() : PhosphorIcons.prohibit(),
                size: 20,
                color: isBanned ? const Color(0xFF10B981) : Colors.redAccent,
              ),
              const SizedBox(width: 12),
              Text(
                isBanned ? 'Разблокировать' : 'Заблокировать',
                style: TextStyle(
                  color: isBanned ? const Color(0xFF10B981) : Colors.redAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(PhosphorIcons.users(), size: 80, color: Colors.grey.withValues(alpha: 0.2)),
          const SizedBox(height: 16),
          Text(
            'Пользователи не найдены',
            style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
