import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/translation_service.dart';

class ProductSpecsSection extends StatelessWidget {
  final AdModel ad;
  final String lang;

  const ProductSpecsSection({
    super.key,
    required this.ad,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final fields = ad.extraFields ?? {};
    final displayFields = fields.entries.where((e) {
      final val = e.value?.toString() ?? '';
      if (val.isEmpty || val == 'null') return false;
      if (e.key == 'subCategory') return false;
      return true;
    }).toList();

    if (displayFields.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            TranslationService.t('specs_label', lang),
            style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ...displayFields.map((e) {
            String key = e.key;
            if (key == 'carBrand') {
              key = TranslationService.t('car_brand', lang);
            } else if (key == 'carModel') {
              key = TranslationService.t('car_model', lang);
            } else if (key == 'carYear') {
              key = TranslationService.t('car_year', lang);
            } else if (key == 'carBody') {
              key = TranslationService.t('car_body', lang);
            } else if (key == 'carTransmission') {
              key = TranslationService.t('car_transmission', lang);
            } else if (key == 'carDrive') {
              key = TranslationService.t('car_drive', lang);
            } else if (key == 'carFuel') {
              key = TranslationService.t('car_fuel', lang);
            } else if (key == 'carColor') {
              key = TranslationService.t('car_color', lang);
            } else if (key == 'carEngine') {
              key = TranslationService.t('car_engine', lang);
            } else if (key == 'carMileage') {
              key = TranslationService.t('car_mileage', lang);
            } else if (key == 'reRooms') {
              key = TranslationService.t('re_rooms', lang);
            } else if (key == 'reFloor') {
              key = TranslationService.t('re_floor', lang);
            } else if (key == 'reArea') {
              key = TranslationService.t('re_area', lang);
            } else if (key == 'malAge') {
              key = TranslationService.t('livestock_age', lang);
            } else if (key == 'malWeight') {
              key = TranslationService.t('livestock_weight', lang);
            } else if (key == 'malBreed') {
              key = TranslationService.t('livestock_breed', lang);
            }

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Text(key, style: TextStyle(color: Colors.grey[600], fontSize: 14)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      TranslationService.translateSpecValue(e.value.toString(), lang),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
