import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:iqmarket/models/message_model.dart';
import 'package:iqmarket/services/chat_service.dart';
import 'package:iqmarket/services/notification_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/widgets/phone_required_bottom_sheet.dart';

class ChatOfferActions {
  static Future<void> acceptOffer(
    BuildContext context,
    MessageModel msg,
    String lang,
  ) async {
    try {
      await ChatService.updateOfferStatus(
        msg.senderId,
        msg.id,
        'accepted',
        offerId: msg.offerId,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(TranslationService.t('offer_accepted_msg', lang)),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error accepting offer: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(TranslationService.t('errOfferRespond', lang)),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  static Future<void> declineOffer(
    BuildContext context,
    MessageModel msg,
    String lang,
  ) async {
    try {
      await ChatService.updateOfferStatus(
        msg.senderId,
        msg.id,
        'rejected',
        offerId: msg.offerId,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(TranslationService.t('offer_rejected_msg', lang)),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error declining offer: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(TranslationService.t('errOfferRespond', lang)),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  static void voiceOffer(BuildContext context, String lang) {
    NotificationService.notify(
      context,
      TranslationService.t('voice_reply_title', lang),
      TranslationService.t('voice_reply_desc', lang),
      isSuccess: true,
    );
  }

  static Future<void> callOffer(
    BuildContext context, {
    required String? otherUserPhone,
    required String fallbackPhone,
    required String targetUserName,
    required FocusNode msgFocusNode,
    required String lang,
  }) async {
    final phoneNum = (otherUserPhone != null && otherUserPhone.isNotEmpty)
        ? otherUserPhone
        : fallbackPhone;
    if (phoneNum.trim().isNotEmpty) {
      final url = Uri.parse('tel:$phoneNum');
      try {
        if (await canLaunchUrl(url)) {
          await launchUrl(url);
        } else {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(TranslationService.t('errNoPhoneCallApp', lang)),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                TranslationService.t('errCall', lang).replaceAll('{error}', e.toString()),
              ),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } else {
      PhoneRequiredBottomSheet.showMissingNotice(
        context,
        targetUserName: targetUserName,
        onChatTap: () => msgFocusNode.requestFocus(),
      );
    }
  }
}
