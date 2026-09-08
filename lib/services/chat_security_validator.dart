import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:iqmarket/models/message_model.dart';
import 'package:iqmarket/services/analytics_service.dart';
import 'package:iqmarket/services/chat_service.dart';
import 'package:iqmarket/services/user_service.dart';

class ChatValidationResult {
  final bool isValid;
  final bool isWrongAccount;
  final String? activeChatId;
  final Stream<List<MessageModel>> messagesStream;

  const ChatValidationResult({
    required this.isValid,
    required this.isWrongAccount,
    this.activeChatId,
    required this.messagesStream,
  });

  factory ChatValidationResult.success(
    String activeChatId,
    Stream<List<MessageModel>> stream,
  ) {
    return ChatValidationResult(
      isValid: true,
      isWrongAccount: false,
      activeChatId: activeChatId,
      messagesStream: stream,
    );
  }

  factory ChatValidationResult.denied({bool isWrongAccount = false}) {
    return ChatValidationResult(
      isValid: false,
      isWrongAccount: isWrongAccount,
      activeChatId: null,
      messagesStream: const Stream.empty(),
    );
  }
}

class ChatSecurityValidator {
  static Future<ChatValidationResult> validate({
    required String chatId,
    required String otherUserId,
    required bool isFromPush,
  }) async {
    final uid = UserService.currentUid;
    if (uid == null) {
      return ChatValidationResult.denied();
    }

    try {
      final docSnap = await FirebaseFirestore.instance.collection('chats').doc(chatId).get();
      if (!docSnap.exists) {
        debugPrint('[CHAT_SECURITY] Chat $chatId not found. Falling back to default chatId.');
        final fallbackChatId = ChatService.getChatId(otherUserId);
        final stream = ChatService.getMessagesStream(otherUserId);

        AnalyticsService.logPushNavigation('chat_fallback_triggered', extra: {
          'attempted_chat_id': chatId,
          'fallback_chat_id': fallbackChatId,
          'is_from_push': isFromPush ? 'true' : 'false',
        });
        AnalyticsService.logPushNavigation('chat_opened', extra: {
          'chat_id': fallbackChatId,
          'mode': 'fallback',
          'is_from_push': isFromPush ? 'true' : 'false',
        });

        if (UserService.currentUid != null) {
          ChatService.markAsRead(otherUserId);
        }

        return ChatValidationResult.success(fallbackChatId, stream);
      }

      final List<dynamic> users = docSnap.data()?['users'] ?? [];
      if (!users.contains(uid)) {
        debugPrint(
          '[CHAT_SECURITY] SECURITY WARNING: User $uid tried to access chat $chatId but is not a participant!',
        );

        AnalyticsService.logPushNavigation('chat_access_denied', extra: {
          'chat_id': chatId,
          'uid': uid,
          'is_from_push': isFromPush ? 'true' : 'false',
        });

        return ChatValidationResult.denied(isWrongAccount: true);
      }

      // Valid participant
      final stream = ChatService.getMessagesStreamWithChatId(chatId);
      AnalyticsService.logPushNavigation('chat_validated_success', extra: {'chat_id': chatId});
      AnalyticsService.logPushNavigation('chat_opened', extra: {
        'chat_id': chatId,
        'mode': 'validated',
        'is_from_push': isFromPush ? 'true' : 'false',
      });

      if (UserService.currentUid != null) {
        ChatService.markAsRead(otherUserId);
      }

      return ChatValidationResult.success(chatId, stream);
    } catch (e, stack) {
      debugPrint('[CHAT_SECURITY] Error validating chatId: $e');
      bool wrongAccount = false;
      if (e is FirebaseException && e.code == 'permission-denied') {
        AnalyticsService.logPermissionDenied(
          chatId: chatId,
          operation: 'read',
          type: 'chat_doc',
        );
        wrongAccount = true;
      }
      FirebaseCrashlytics.instance.recordError(
        e,
        stack,
        reason: 'Error validating chatId',
        information: [
          'chatId: $chatId',
          'otherId: $otherUserId',
          'isFromPush: ${isFromPush ? "true" : "false"}',
        ],
      );
      return ChatValidationResult.denied(isWrongAccount: wrongAccount);
    }
  }
}
