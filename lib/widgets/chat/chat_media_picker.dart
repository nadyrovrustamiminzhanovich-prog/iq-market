import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:iqmarket/constants/chat_limits_config.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/analytics_service.dart';
import 'package:iqmarket/services/chat_service.dart';
import 'package:iqmarket/services/file_service.dart';
import 'package:iqmarket/services/translation_service.dart';

class ChatMediaPicker {
  static Future<void> pickAndSendMedia({
    required BuildContext context,
    required AdModel ad,
    required String otherUserId,
    required String currentUserName,
    required String lang,
    required bool isUserBlocked,
    required VoidCallback onSentSound,
    required VoidCallback onScrollToBottom,
    required void Function(String msgId, String localPath) onImagePending,
    required void Function(String msgId, String sourcePath, String chatId) onUploadCompressed,
  }) async {
    if (isUserBlocked) return;
    final picker = ImagePicker();
    List<XFile> files;
    try {
      files = await picker.pickMultiImage(
        imageQuality: 90,
        maxWidth: 1440,
        maxHeight: 1440,
        limit: ChatLimitsConfig.maxPhotosPerBatch,
      );
    } catch (e) {
      debugPrint('Error picking chat images: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              TranslationService.t('errOpenGalleryCamera', lang)
                  .replaceAll('{error}', e.toString()),
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (files.isEmpty) return;

    if (files.length > ChatLimitsConfig.maxPhotosPerBatch) {
      files = files.sublist(0, ChatLimitsConfig.maxPhotosPerBatch);
    }

    try {
      final chatId = ChatService.getChatId(otherUserId);
      await ChatService.createChatIfNeeded(ad, recipientId: otherUserId);

      for (final file in files) {
        await _sendOnePickedImage(
          context: context,
          file: file,
          ad: ad,
          otherUserId: otherUserId,
          currentUserName: currentUserName,
          chatId: chatId,
          lang: lang,
          onSentSound: onSentSound,
          onScrollToBottom: onScrollToBottom,
          onImagePending: onImagePending,
          onUploadCompressed: onUploadCompressed,
        );
      }
    } catch (e, stack) {
      final String cid = ChatService.getChatId(otherUserId);
      AnalyticsService.logStoragePermissionError(e, stack, 'chat_media/$cid');
      FirebaseCrashlytics.instance.recordError(
        e,
        stack,
        reason: 'Error sending photo in chat',
        information: ['chatId: $cid'],
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              TranslationService.t('errPrefix', lang).replaceAll('{error}', e.toString()),
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  static Future<void> _sendOnePickedImage({
    required BuildContext context,
    required XFile file,
    required AdModel ad,
    required String otherUserId,
    required String currentUserName,
    required String chatId,
    required String lang,
    required VoidCallback onSentSound,
    required VoidCallback onScrollToBottom,
    required void Function(String msgId, String localPath) onImagePending,
    required void Function(String msgId, String sourcePath, String chatId) onUploadCompressed,
  }) async {
    final msgId = await ChatService.sendMessage(
      ad: ad,
      text: 'Фото',
      type: 'image',
      mediaUrl: '',
      senderName: currentUserName,
      recipientId: otherUserId,
    );

    if (msgId != null) {
      onImagePending(msgId, file.path);
      onSentSound();
      onScrollToBottom();
      onUploadCompressed(msgId, file.path, chatId);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(TranslationService.t('errSendPhoto', lang)),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  static void uploadCompressedImageInBackground({
    required String msgId,
    required String sourcePath,
    required String chatId,
    required void Function(String msgId, String path, String chatId) onUpload,
  }) async {
    try {
      final uploadFile = await FileService.compressForPreset(
        File(sourcePath),
        ImageCompressionPreset.chatPhoto,
      );
      onUpload(msgId, uploadFile.path, chatId);
    } catch (e) {
      debugPrint('[CHAT_SCREEN] Error in background photo compress: $e');
      onUpload(msgId, sourcePath, chatId);
    }
  }
}
