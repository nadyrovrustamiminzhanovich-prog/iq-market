import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/screens/admin/admin_panel_screen.dart';
import 'package:iqmarket/screens/favorites_screen.dart';
import 'package:iqmarket/screens/help_center_screen.dart';
import 'package:iqmarket/screens/legal_info_screen.dart';
import 'package:iqmarket/screens/notifications_screen.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/translations/profile_strings.dart';

class ProfileMenuSection extends StatelessWidget {
  final bool isGuest;
  final bool isDark;
  final String lang;
  final String accType;
  final Map<String, Map<String, dynamic>> themes;
  final String currentTheme;
  final Color primaryColor;
  final Color surfaceColor;
  final Color txtColor;
  final Color subtxtColor;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenMyAds;
  final VoidCallback onOpenSecurityDialog;
  final VoidCallback onOpenStore;
  final VoidCallback onShowAboutDialog;
  final Function(AdModel)? onShowProductDetails;

  const ProfileMenuSection({
    super.key,
    required this.isGuest,
    required this.isDark,
    required this.lang,
    required this.accType,
    required this.themes,
    required this.currentTheme,
    required this.primaryColor,
    required this.surfaceColor,
    required this.txtColor,
    required this.subtxtColor,
    required this.onOpenSettings,
    required this.onOpenMyAds,
    required this.onOpenSecurityDialog,
    required this.onOpenStore,
    required this.onShowAboutDialog,
    this.onShowProductDetails,
  });

  String _t(String key) =>
      profileStrings[key]?[lang] ??
      profileStrings[key]?['Русский'] ??
      TranslationService.t(key, lang);

  Widget _buildMenuSectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(left: 6, bottom: 8),
        child: Text(
          title.toUpperCase(),
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: subtxtColor.withValues(alpha: 0.75),
            letterSpacing: 0.8,
          ),
        ),
      );

  Widget _buildMenuCard(List<Widget> children) => Container(
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 20,
              offset: const Offset(0, 10),
            )
          ],
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04),
            width: 1.2,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Column(children: children),
        ),
      );

  Widget _buildListItemDivider() => Divider(
        height: 1,
        thickness: 0.8,
        color: subtxtColor.withValues(alpha: 0.06),
        indent: 64,
        endIndent: 16,
      );

  Widget _buildListItem(IconData icon, String label, VoidCallback onTap) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        primaryColor.withValues(alpha: 0.12),
                        primaryColor.withValues(alpha: 0.04),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: primaryColor, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    label,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w500,
                      fontSize: 15,
                      color: txtColor,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 12,
                  color: subtxtColor.withValues(alpha: 0.35),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {}
    final providers = user?.providerData.map((p) => p.providerId).toList() ?? [];
    final isEmailUser = providers.contains('password');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // GROUP 1: Личный кабинет
          if (!isGuest) ...[
            _buildMenuSectionTitle(_t('personal_data')),
            _buildMenuCard([
              _buildListItem(Icons.person_outline_rounded, _t('personal_data'), onOpenSettings),
              _buildListItemDivider(),
              _buildListItem(Icons.grid_view_rounded, _t('my_ads'), onOpenMyAds),
              _buildListItemDivider(),
              _buildListItem(Icons.chat_bubble_outline_rounded, _t('chats'), () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => NotificationsScreen(lang: lang)),
                );
              }),
              _buildListItemDivider(),
              _buildListItem(Icons.favorite_border_rounded, _t('favorites'), () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => FavoritesScreen(
                      lang: lang,
                      themes: themes,
                      currentTheme: currentTheme,
                      onShowDetails: onShowProductDetails ?? (_) {},
                    ),
                  ),
                );
              }),
            ]),
            const SizedBox(height: 25),
          ],

          // GROUP 2: Система
          if (isEmailUser || accType == 'admin') ...[
            _buildMenuSectionTitle(_t('system')),
            _buildMenuCard([
              if (isEmailUser)
                _buildListItem(Icons.security_rounded, _t('security'), onOpenSecurityDialog),
              if (isEmailUser && accType == 'admin') _buildListItemDivider(),
              if (_isAdmin(accType))
                _buildListItem(Icons.admin_panel_settings_outlined, _t('admin_panel'), () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const AdminPanelScreen()),
                  );
                }),
            ]),
            const SizedBox(height: 25),
          ],

          // GROUP 3: Информация
          _buildMenuSectionTitle(_t('info_title')),
          _buildMenuCard([
            _buildListItem(Icons.help_outline_rounded, _t('help'), () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => HelpCenterScreen(lang: lang)),
              );
            }),
            _buildListItemDivider(),
            _buildListItem(Icons.description_outlined, _t('legal'), () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => LegalInfoScreen(lang: lang)),
              );
            }),
            _buildListItemDivider(),
            _buildListItem(Icons.star_rate_rounded, _t('rate_app'), onOpenStore),
            _buildListItemDivider(),
            _buildListItem(Icons.info_outline_rounded, _t('about'), onShowAboutDialog),
          ]),
        ],
      ),
    );
  }

  bool _isAdmin(String accountType) => accountType == 'admin';
}
