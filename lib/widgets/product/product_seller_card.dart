import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:iqmarket/services/translation_service.dart';

class ProductSellerCard extends StatelessWidget {
  final AdModel ad;
  final UserModel? seller;
  final String lang;
  final VoidCallback onTap;

  const ProductSellerCard({
    super.key,
    required this.ad,
    this.seller,
    required this.lang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        color: Colors.white,
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: const Color(0xFFF1F5F9),
              backgroundImage: (seller != null && seller!.photoUrl.isNotEmpty && seller!.photoUrl.startsWith('http'))
                  ? ResizeImage(CachedNetworkImageProvider(seller!.photoUrl), width: 150)
                  : null,
              child: (seller == null || seller!.photoUrl.isEmpty || !seller!.photoUrl.startsWith('http'))
                  ? const Icon(Icons.person)
                  : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    seller?.name ?? ad.userName,
                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    seller != null
                        ? (() {
                            final date = seller!.registrationDate;
                            final dateStr =
                                "${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}";
                            if (lang == 'Қазақша') {
                              return '$dateStr жылдан бастап IQ-Market-те';
                            } else if (lang == 'Уйғурчә') {
                              return '$dateStr-жилдин башлап IQ-Market-тә';
                            } else {
                              return 'На IQ-Market с $dateStr года';
                            }
                          })()
                        : TranslationService.t('iq_seller', lang),
                    style: GoogleFonts.inter(fontSize: 13, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}
