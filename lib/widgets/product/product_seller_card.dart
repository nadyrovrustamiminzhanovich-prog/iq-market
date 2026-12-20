import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/user_model.dart';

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
    final DateTime? sellerRegDate =
        (seller != null && seller!.hasRegistrationDate) ? seller!.registrationDate : null;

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
                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    UserModel.formatMemberSince(sellerRegDate, lang),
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
