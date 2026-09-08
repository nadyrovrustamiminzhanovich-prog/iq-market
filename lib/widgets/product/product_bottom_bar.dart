import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';

class ProductBottomBar extends StatelessWidget {
  final AdModel ad;
  final bool isDeleted;
  final String lang;
  final VoidCallback onCall;
  final VoidCallback onChat;

  const ProductBottomBar({
    super.key,
    required this.ad,
    required this.isDeleted,
    required this.lang,
    required this.onCall,
    required this.onChat,
  });

  @override
  Widget build(BuildContext context) {
    if (isDeleted) {
      final removedLabel = lang == 'Қазақша'
          ? 'Хабарландыру жойылған'
          : lang == 'Уйғурчә'
              ? 'Елан өчүрүлгән'
              : 'Объявление удалено';
      final removedDesc = lang == 'Қазақша'
          ? 'Бұл хабарландыру енді қолжетімді емес'
          : lang == 'Уйғурчә'
              ? 'Бу елан әнди мәвҗут әмәс'
              : 'Оно больше недоступно';
      return Container(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.of(context).padding.bottom > 0 ? MediaQuery.of(context).padding.bottom : 12,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFFFEF2F2),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20, offset: Offset(0, -5))],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    removedLabel,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFFB91C1C),
                    ),
                  ),
                  Text(
                    removedDesc,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFFDC2626),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Своё объявление — без панели
    if (UserService.currentUid == ad.userId) return const SizedBox.shrink();

    // Архивное объявление — показываем информационную плашку вместо кнопок
    final bool isArchived = ad.status != 'active' || !ad.active;
    if (isArchived) {
      final archivedLabel = lang == 'Қазақша'
          ? 'Мұрағатта'
          : lang == 'Уйғурчә'
              ? 'Архивта'
              : 'В архиве';
      final archivedDesc = lang == 'Қазақша'
          ? 'Байланысу мүмкін емес'
          : lang == 'Уйғурчә'
              ? 'Мурасиет қилиш мүмкин әмәс'
              : 'Объявление недоступно';
      return Container(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.of(context).padding.bottom > 0 ? MediaQuery.of(context).padding.bottom : 12,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFFFFF7ED),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20, offset: Offset(0, -5))],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFFB923C).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.archive_rounded, color: Color(0xFFF97316), size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    archivedLabel,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF9A3412),
                    ),
                  ),
                  Text(
                    archivedDesc,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFFC2410C),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Активное объявление — обычные кнопки
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        MediaQuery.of(context).padding.bottom > 0 ? MediaQuery.of(context).padding.bottom : 8,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20, offset: Offset(0, -5))],
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onCall,
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.phone_rounded, color: Colors.white),
                      const SizedBox(width: 10),
                      Text(
                        TranslationService.t('call_btn', lang),
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton(
              onPressed: onChat,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A80F0),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: Text(
                TranslationService.t('write_btn', lang),
                style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
