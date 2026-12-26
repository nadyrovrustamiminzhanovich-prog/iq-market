import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:iqmarket/services/chat_service.dart';
import 'package:iqmarket/services/file_service.dart';
import 'package:iqmarket/services/analytics_service.dart';

class ChatUploadManager {
  static const Duration timeout = Duration(seconds: 90);

  static Future<void> cleanupOrphanedVoiceTempFiles() async {
    try {
      final dir = await getTemporaryDirectory();
      final cutoff = DateTime.now().subtract(const Duration(hours: 1));
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = entity.path.split(Platform.pathSeparator).last;
        if (!name.startsWith('voice_') || !name.endsWith('.m4a')) continue;
        try {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete();
          }
        } catch (e) {
          debugPrint('[ChatUploadManager] Could not remove stale voice temp file ${entity.path}: $e');
        }
      }
    } catch (e) {
      debugPrint('[ChatUploadManager] Voice temp cleanup skipped: $e');
    }
  }

  static Future<void> markUploadFailed(String otherUserId, String msgId) async {
    try {
      await ChatService.updateMessage(otherUserId, msgId, {'uploadFailed': true});
    } catch (e) {
      debugPrint('[ChatUploadManager] Could not persist uploadFailed for $msgId: $e');
    }
  }

  static bool isRetryableError(Object e) {
    if (e is TimeoutException) return true;
    if (e is FirebaseException) {
      const retryableCodes = {
        'permission-denied',
        'unauthorized',
        'retry-limit-exceeded',
        'canceled',
        'unknown',
      };
      return retryableCodes.contains(e.code);
    }
    return true;
  }

  static Future<bool> attachUploadedMediaWithRetry({
    required String otherUserId,
    required String msgId,
    required Reference storageRef,
    required String storagePathForLogging,
  }) async {
    const attachDelaysMs = [1000, 3000, 6000];
    for (int i = 0; i <= attachDelaysMs.length; i++) {
      try {
        final url = await storageRef.getDownloadURL();
        await ChatService.updateMessage(otherUserId, msgId, {
          'mediaUrl': url,
          'uploadFailed': false,
        });
        return true;
      } catch (e, stack) {
        final isLastAttempt = i == attachDelaysMs.length;
        debugPrint('[ChatUploadManager] Attach attempt ${i + 1} failed for $msgId: $e');
        if (isLastAttempt) {
          AnalyticsService.logStoragePermissionError(e, stack, storagePathForLogging);
          await markUploadFailed(otherUserId, msgId);
          return false;
        }
        await Future.delayed(Duration(milliseconds: attachDelaysMs[i]));
      }
    }
    return false;
  }

  static UploadTask uploadVoice({
    required String otherUserId,
    required String msgId,
    required String path,
    required String chatId,
    required void Function(bool success) onComplete,
    required void Function(Object error, StackTrace stack) onError,
  }) {
    final task = FileService.uploadFileWithTask(
      File(path),
      'voice_messages/$chatId',
      customFileName: '$msgId.m4a',
    );

    task.timeout(
      timeout,
      onTimeout: () => throw TimeoutException('Voice upload timed out after ${timeout.inSeconds}s'),
    ).then((snapshot) async {
      final attached = await attachUploadedMediaWithRetry(
        otherUserId: otherUserId,
        msgId: msgId,
        storageRef: snapshot.ref,
        storagePathForLogging: 'voice_messages/$chatId',
      );
      if (attached) {
        try {
          await File(path).delete();
        } catch (e) {
          debugPrint('[ChatUploadManager] Could not delete temp voice file $path: $e');
        }
      }
      onComplete(attached);
    }).catchError((e, stack) {
      onError(e, stack);
    });

    return task;
  }

  static UploadTask uploadImage({
    required String otherUserId,
    required String msgId,
    required String path,
    required String chatId,
    required void Function(bool success) onComplete,
    required void Function(Object error, StackTrace stack) onError,
  }) {
    final task = FileService.uploadFileWithTask(
      File(path),
      'chat_media/$chatId',
      customFileName: '$msgId.jpg',
    );

    task.timeout(
      timeout,
      onTimeout: () => throw TimeoutException('Photo upload timed out after ${timeout.inSeconds}s'),
    ).then((snapshot) async {
      final attached = await attachUploadedMediaWithRetry(
        otherUserId: otherUserId,
        msgId: msgId,
        storageRef: snapshot.ref,
        storagePathForLogging: 'chat_media/$chatId',
      );
      if (attached && path.contains('_iqcomp_')) {
        try {
          await File(path).delete();
        } catch (e) {
          debugPrint('[ChatUploadManager] Could not delete temp image file $path: $e');
        }
      }
      onComplete(attached);
    }).catchError((e, stack) {
      onError(e, stack);
    });

    return task;
  }
}
