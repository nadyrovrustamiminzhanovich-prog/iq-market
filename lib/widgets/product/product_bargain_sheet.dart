import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/screens/chat_screen.dart';
import 'package:iqmarket/services/chat_service.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/widgets/auth_gate_bottom_sheet.dart';
import 'package:iqmarket/widgets/phone_required_bottom_sheet.dart';

class ProductBargainSheet {
  static String _formatPrice(double price, String lang) {
    return price > 0
        ? '${NumberFormat.decimalPattern('ru').format(price.toInt())} ₸'
        : TranslationService.t('by_agreement', lang);
  }

  static Future<void> show({
    required BuildContext context,
    required AdModel ad,
    required String lang,
  }) async {
    if (FirebaseAuth.instance.currentUser == null) {
      await AuthGateBottomSheet.show(
        context,
        message: TranslationService.t('auth_bargain_prompt', lang),
      );
      return;
    }

    // Проверяем наличие номера телефона у покупателя перед предлогом цены
    final currentUid = FirebaseAuth.instance.currentUser!.uid;
    final currentUserModel = await UserService.getUserById(currentUid);
    final userPhone = (currentUserModel?.phone.isNotEmpty == true)
        ? currentUserModel!.phone
        : (StorageService.getString('user_phone') ?? '');

    if (userPhone.trim().isEmpty) {
      if (!context.mounted) return;
      final saved = await PhoneRequiredBottomSheet.showInput(
        context,
        subtitle:
            'Чтобы продавец мог связаться с вами по поводу вашего предложения, пожалуйста, укажите ваш номер телефона.',
      );
      if (!saved) return;
    }
    if (!context.mounted) return;

    final currentPrice = ad.price;
    final initialPrice = currentPrice > 0 ? (currentPrice * 0.9).toInt() : 0;
    final controller = TextEditingController(
      text: initialPrice > 0
          ? NumberFormat.decimalPattern('ru').format(initialPrice).replaceAll(',', ' ')
          : '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        bool isSending = false;
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            return Container(
              padding: EdgeInsets.fromLTRB(
                24,
                24,
                24,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    TranslationService.t('bargain_propose', lang),
                    style: GoogleFonts.inter(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    TranslationService.t('bargain_enter_sum', lang),
                    style: TextStyle(color: Colors.grey[600], fontSize: 14, height: 1.5),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    enabled: !isSending,
                    style: GoogleFonts.inter(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF4A80F0),
                    ),
                    inputFormatters: [
                      TextInputFormatter.withFunction((oldValue, newValue) {
                        if (newValue.text.isEmpty) return newValue;
                        final cleanText = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
                        if (cleanText.isEmpty) return newValue.copyWith(text: '');
                        final double price = double.tryParse(cleanText) ?? 0;
                        final String formattedText = NumberFormat.decimalPattern('ru')
                            .format(price.toInt())
                            .replaceAll(',', ' ');
                        return newValue.copyWith(
                          text: formattedText,
                          selection: TextSelection.collapsed(offset: formattedText.length),
                        );
                      }),
                    ],
                    decoration: InputDecoration(
                      prefixText: '₸ ',
                      hintText: '0',
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 14, color: Colors.grey[400]),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${TranslationService.t('min_price', lang)} ${_formatPrice(currentPrice * 0.7, lang)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.grey[400], fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSending
                          ? null
                          : () async {
                              final cleanStr = controller.text.replaceAll(RegExp(r'[^0-9]'), '');
                              final offeredPrice = double.tryParse(cleanStr) ?? 0;

                              if (offeredPrice <= 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(TranslationService.t('price_too_low', lang)),
                                  ),
                                );
                                return;
                              }

                              setModalState(() => isSending = true);
                              try {
                                double livePrice = currentPrice;
                                String liveStatus = 'active';
                                try {
                                  final adDoc = await FirebaseFirestore.instance
                                      .collection('ads')
                                      .doc(ad.id)
                                      .get();
                                  if (adDoc.exists) {
                                    livePrice = (adDoc.data()?['price'] as num?)?.toDouble() ??
                                        currentPrice;
                                    liveStatus =
                                        (adDoc.data()?['status'] as String?) ?? 'active';
                                  }
                                } catch (_) {}

                                if (liveStatus != 'active') {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          TranslationService.t(
                                            'ad_reserved_no_offer',
                                            lang,
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                  if (modalContext.mounted) {
                                    Navigator.pop(modalContext);
                                  }
                                  return;
                                }

                                if (offeredPrice < livePrice * 0.7) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          TranslationService.t('price_too_low', lang),
                                        ),
                                      ),
                                    );
                                  }
                                  return;
                                }

                                await ChatService.sendOffer(ad: ad, price: offeredPrice);
                                if (modalContext.mounted) {
                                  Navigator.pop(modalContext);
                                }
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        TranslationService.t(
                                          'offer_sent_check_chat',
                                          lang,
                                        ),
                                      ),
                                    ),
                                  );
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (context) => ChatScreen(ad: ad)),
                                  );
                                }
                              } catch (e) {
                                debugPrint('[PRODUCT_DETAILS] sendOffer failed: $e');
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        TranslationService.t('offer_send_failed', lang),
                                      ),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              } finally {
                                if (modalContext.mounted) {
                                  setModalState(() => isSending = false);
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4A80F0),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 64),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        elevation: 0,
                      ),
                      child: isSending
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              TranslationService.t('send_to_seller', lang),
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
