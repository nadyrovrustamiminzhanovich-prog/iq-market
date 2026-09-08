import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:iqmarket/constants/voice_limits_config.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/chat_service.dart';
import 'package:iqmarket/services/translation_service.dart';

class ChatVoiceRecorderController {
  final AudioRecorder recorder;
  bool isRecording = false;
  bool isCancelled = false;
  int recordSeconds = 0;
  Timer? _recordTimer;

  ChatVoiceRecorderController({required this.recorder});

  void dispose() {
    _recordTimer?.cancel();
    if (isRecording) {
      recorder.stop();
    }
  }

  Future<void> startRecording({
    required BuildContext context,
    required String lang,
    required VoidCallback onStateChanged,
    required VoidCallback onMaxDurationReached,
  }) async {
    isCancelled = false;
    final hasPermission = await recorder.hasPermission();
    if (!hasPermission) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.mic_off_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    TranslationService.t('mic_permission_denied', lang),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return;
    }
    HapticFeedback.mediumImpact();
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    try {
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: path,
      );
      isRecording = true;
      recordSeconds = 0;
      isCancelled = false;
      onStateChanged();

      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        recordSeconds++;
        onStateChanged();
        if (recordSeconds >= VoiceLimitsConfig.maxDurationSeconds) {
          _recordTimer?.cancel();
          onMaxDurationReached();
        }
      });
    } catch (e) {
      debugPrint('Error starting voice recorder: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Не удалось запустить диктофон: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> handleRecordingCancelled({
    required VoidCallback onStateChanged,
  }) async {
    if (!isRecording) return;
    isRecording = false;
    isCancelled = true;
    onStateChanged();
    _recordTimer?.cancel();
    final path = await recorder.stop();
    await _cancelRecording(path: path, onStateChanged: onStateChanged);
  }

  Future<void> _cancelRecording({
    required String? path,
    required VoidCallback onStateChanged,
  }) async {
    _recordTimer?.cancel();
    isRecording = false;
    recordSeconds = 0;
    onStateChanged();
    if (path != null) {
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
          debugPrint('Temporary voice recording file deleted: $path');
        }
      } catch (e) {
        debugPrint('Error deleting temporary voice recording: $e');
      }
    }
  }

  Future<void> stopRecording({
    required BuildContext context,
    required AdModel ad,
    required String currentUserName,
    required String otherUserId,
    required String lang,
    required VoidCallback onStateChanged,
    required VoidCallback onTypingReset,
    required VoidCallback onSentSound,
    required void Function(String msgId, String path, String chatId) onUploadVoice,
  }) async {
    _recordTimer?.cancel();
    if (!isRecording) return;
    isRecording = false;
    onStateChanged();

    String? path;
    try {
      await Future.delayed(const Duration(milliseconds: 200));
      path = await recorder.stop();
    } catch (e) {
      debugPrint('Error stopping voice recorder: $e');
    }

    if (isCancelled) {
      await _cancelRecording(path: path, onStateChanged: onStateChanged);
      return;
    }

    if (path == null || recordSeconds < 1) {
      await _cancelRecording(path: path, onStateChanged: onStateChanged);
      if (context.mounted && recordSeconds < 1) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    TranslationService.t('record_too_short', lang),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.orangeAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    if (path.isNotEmpty) {
      onTypingReset();
      final durationVal = recordSeconds;
      final msgId = await ChatService.sendMessage(
        ad: ad,
        text: 'Голосовое сообщение',
        type: 'audio',
        duration: durationVal,
        senderName: currentUserName,
        recipientId: otherUserId,
      );
      if (msgId != null) {
        onSentSound();
        final chatId = ChatService.getChatId(otherUserId);
        onUploadVoice(msgId, path, chatId);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(TranslationService.t('errSendVoiceMsg', lang)),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }
}
