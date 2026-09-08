import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/models/ad_model.dart';

class ProductStatusBanners extends StatelessWidget {
  final AdModel ad;
  final bool isMyAd;
  final String lang;

  const ProductStatusBanners({
    super.key,
    required this.ad,
    required this.isMyAd,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    if (isMyAd && ad.status == 'rejected') {
      return _buildRejectedBanner();
    }

    final String text = isMyAd
        ? (lang == 'Қазақша'
            ? 'Хабарландыру мұрағатта және басқа пайдаланушыларға көрінбейді.'
            : lang == 'Уйғурчә'
                ? 'Елан архивта вә башқа ишлەткүчиләргә көрүнмәйду.'
                : 'Объявление в архиве и не видно другим пользователям.')
        : (lang == 'Қазақша'
            ? 'Хабарландыру мұрағатта. Байланысу мүмкін емес.'
            : lang == 'Уйғурчә'
                ? 'Елан архивта. Мурасиет қилиш мүмкин әмәс.'
                : 'Объявление в архиве. Связаться с продавцом нельзя.');
    return _archivedInfoContainer(icon: Icons.archive_rounded, text: text);
  }

  Widget _archivedInfoContainer({required IconData icon, required String text}) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFFFFF7ED),
        border: Border(
          bottom: BorderSide(color: Color(0xFFFED7AA), width: 1),
          top: BorderSide(color: Color(0xFFFED7AA), width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFFB923C).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFFF97316), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF9A3412),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRejectedBanner() {
    final String title = lang == 'Қазақша'
        ? 'Хабарландыру қабылданбады'
        : lang == 'Уйғурчә'
            ? 'Елан рәт қилинди'
            : 'Объявление отклонено';
    final String subtitlePrefix = lang == 'Қазақша'
        ? 'Себебі: '
        : lang == 'Уйғурчә'
            ? 'Сәвәби: '
            : 'Причина: ';
    final String editTip = lang == 'Қазақша'
        ? 'Түзетіп, модерацияға қайта жіберу үшін қарындашты басыңыз.'
        : lang == 'Уйғурчә'
            ? 'Түзүтүп, модерацияға қайта әвәтиш үчүн қериндашни бесиң.'
            : 'Нажмите карандаш сверху, чтобы исправить и отправить на повторную модерацию.';

    final String reason = (ad.rejectionReason != null && ad.rejectionReason!.trim().isNotEmpty)
        ? ad.rejectionReason!.trim()
        : (lang == 'Қазақша'
            ? 'Модерация ережелеріне сәйкес келмейді'
            : lang == 'Уйғурчә'
                ? 'Модерация қаидилиригә тоғра кәлмәйду'
                : 'Не соответствует правилам размещения');

    return Container(
      width: double.infinity,
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFFFEF2F2),
        border: Border(
          bottom: BorderSide(color: Color(0xFFFECACA), width: 1),
          top: BorderSide(color: Color(0xFFFECACA), width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.block_flipped, color: Color(0xFFDC2626), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF991B1B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$subtitlePrefix$reason',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF7F1D1D),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  editTip,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFB91C1C),
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
