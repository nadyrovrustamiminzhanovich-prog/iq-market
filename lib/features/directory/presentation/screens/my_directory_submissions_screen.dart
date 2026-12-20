import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:provider/provider.dart';

class MyDirectorySubmissionsScreen extends StatefulWidget {
  const MyDirectorySubmissionsScreen({super.key});

  @override
  State<MyDirectorySubmissionsScreen> createState() =>
      _MyDirectorySubmissionsScreenState();
}

class _MyDirectorySubmissionsScreenState
    extends State<MyDirectorySubmissionsScreen> {
  late Future<List<DirectoryItemModel>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final uid = UserService.currentUid;
    _future = uid == null
        ? Future.value([])
        : DirectoryService.getUserSubmissions(uid);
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
        title: Text(
          TranslationService.t('dir_my_submissions', lang),
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF172033),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: Color(0xFF172033)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(_reload);
          await _future;
        },
        child: FutureBuilder<List<DirectoryItemModel>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          size: 48, color: Colors.redAccent),
                      const SizedBox(height: 12),
                      Text(
                        TranslationService.t('dir_load_submissions_err', lang),
                        style: GoogleFonts.inter(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => setState(_reload),
                        child: Text(TranslationService.t('try_again', lang)),
                      ),
                    ],
                  ),
                ),
              );
            }
            final items = snapshot.data ?? [];
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.55,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.inbox_outlined,
                                size: 64, color: Colors.grey.shade300),
                            const SizedBox(height: 14),
                            Text(
                              TranslationService.t('dir_no_submissions_title', lang),
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF667085),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              TranslationService.t('dir_no_submissions_sub', lang),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: const Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = items[index];
                final Color badgeBg;
                final Color badgeText;
                final String badgeLabel;
                if (item.status == 'approved') {
                  badgeBg = const Color(0xFFEAF8F3);
                  badgeText = const Color(0xFF16A879);
                  badgeLabel = TranslationService.t('dir_approved', lang);
                } else if (item.status == 'rejected') {
                  badgeBg = const Color(0xFFFEE2E2);
                  badgeText = const Color(0xFFB91C1C);
                  badgeLabel = TranslationService.t('dir_rejected', lang);
                } else {
                  badgeBg = const Color(0xFFFEF3C7);
                  badgeText = const Color(0xFFB45309);
                  badgeLabel = TranslationService.t('dir_pending', lang);
                }

                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DirectoryDetailScreen(item: item),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: item.section.gradientColors.first,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                item.section.flatTitle(lang),
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: item.section.accentColor,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                badgeLabel,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: badgeText,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          DirectoryActionHelpers.capitalizeFirst(item.title),
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF172033),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item.city}${item.address.isNotEmpty ? ' • ${DirectoryActionHelpers.capitalizeFirst(item.address)}' : ''}',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: const Color(0xFF667085),
                          ),
                        ),
                        if (item.status == 'rejected' &&
                            item.rejectionReason.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: const Color(0xFFFECACA)),
                            ),
                            child: Text(
                              '${TranslationService.t('dir_reason_prefix', lang)}${item.rejectionReason}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: const Color(0xFFB91C1C),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final edited = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => DirectorySubmitScreen(
                                    initialSection: item.section,
                                    initialCity: item.city,
                                    existingItem: item,
                                    isAdminMode: false,
                                  ),
                                ),
                              );
                              if (edited == true && mounted) {
                                setState(_reload);
                              }
                            },
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: Text(
                              TranslationService.t('dir_edit_btn', lang),
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF2864E8),
                              backgroundColor: const Color(0xFFEEF3FD),
                              side: const BorderSide(color: Color(0xFFD4E1FA)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
