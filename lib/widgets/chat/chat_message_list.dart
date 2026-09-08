import 'package:flutter/material.dart';
import 'package:iqmarket/models/message_model.dart';
import 'package:iqmarket/widgets/chat/chat_bubbles.dart';
import 'package:iqmarket/widgets/chat/chat_date_header.dart';

class ChatMessageList extends StatelessWidget {
  final List<MessageModel> messages;
  final ScrollController scrollController;
  final String lang;
  final String? sellerAvatarUrl;
  final Color myColor;
  final Color otherColor;
  final String? currentPlayingId;
  final Duration currentPos;
  final Duration currentDur;
  final Map<String, String> localImagePaths;
  final void Function(String id, String url) onPlayVoice;
  final void Function(MessageModel msg) onLongPress;
  final void Function(String url) onImageTap;
  final void Function(MessageModel msg) onRetryUpload;
  final Future<void> Function(MessageModel msg) onAcceptOffer;
  final Future<void> Function(MessageModel msg) onDeclineOffer;
  final VoidCallback onVoiceOffer;
  final VoidCallback onCallOffer;

  const ChatMessageList({
    super.key,
    required this.messages,
    required this.scrollController,
    required this.lang,
    this.sellerAvatarUrl,
    required this.myColor,
    required this.otherColor,
    this.currentPlayingId,
    required this.currentPos,
    required this.currentDur,
    required this.localImagePaths,
    required this.onPlayVoice,
    required this.onLongPress,
    required this.onImageTap,
    required this.onRetryUpload,
    required this.onAcceptOffer,
    required this.onDeclineOffer,
    required this.onVoiceOffer,
    required this.onCallOffer,
  });

  @override
  Widget build(BuildContext context) {
    final groupedItems = <dynamic>[];

    for (int i = 0; i < messages.length; i++) {
      final msg = messages[i];
      groupedItems.add(msg);

      final date = DateTime(msg.timestamp.year, msg.timestamp.month, msg.timestamp.day);
      final nextMsg = (i + 1 < messages.length) ? messages[i + 1] : null;
      final nextDate = nextMsg != null
          ? DateTime(nextMsg.timestamp.year, nextMsg.timestamp.month, nextMsg.timestamp.day)
          : null;

      if (nextDate == null || date != nextDate) {
        groupedItems.add(date);
      }
    }

    return ListView.builder(
      controller: scrollController,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 110),
      itemCount: groupedItems.length,
      itemBuilder: (context, index) {
        final item = groupedItems[index];
        if (item is DateTime) {
          return ChatDateHeader(
            key: ValueKey('date_${item.millisecondsSinceEpoch}'),
            date: item,
          );
        }
        final msg = item as MessageModel;
        return ChatBubble(
          key: ValueKey(msg.id),
          msg: msg,
          lang: lang,
          sellerAvatarUrl: sellerAvatarUrl,
          myBubbleColor: myColor,
          otherBubbleColor: otherColor,
          textColor: Colors.white,
          subTextColor: Colors.white70,
          onPlayVoice: onPlayVoice,
          isPlaying: currentPlayingId == msg.id,
          currentPos: currentPos,
          currentDur: currentDur,
          onLongPress: onLongPress,
          onImageTap: onImageTap,
          localImagePath: localImagePaths[msg.id],
          onRetryUpload: onRetryUpload,
          onAcceptOffer: () => onAcceptOffer(msg),
          onDeclineOffer: () => onDeclineOffer(msg),
          onVoiceOffer: onVoiceOffer,
          onCallOffer: onCallOffer,
        );
      },
    );
  }
}
