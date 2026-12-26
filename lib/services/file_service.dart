import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:iqmarket/services/analytics_service.dart';

/// Пресеты умного многопроходного JPEG-сжатия для разных типов медиа.
/// JPEG сохраняется намеренно: `functions/ad_preview.js` (jimp), Telegram
/// `sendMediaGroup` и Gemini (`image/jpeg`) требуют JPEG/PNG.
enum ImageCompressionPreset {
  adPhoto,
  directoryPhoto,
  directoryMenu,
  reviewPhoto,
  chatPhoto,
  avatar,
  document,
}

class _CompressionSpec {
  final int minSize1;
  final int quality1;
  final int targetMaxBytes;
  final int minSize2;
  final int quality2;
  final int minSize3;
  final int quality3;

  const _CompressionSpec({
    required this.minSize1,
    required this.quality1,
    required this.targetMaxBytes,
    required this.minSize2,
    required this.quality2,
    required this.minSize3,
    required this.quality3,
  });
}

class FileService {
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Test hook to override file upload behavior in widget/unit tests
  static UploadTask Function(File file, String folder, {String? customFileName})? uploadFileWithTaskOverride;

  // 🔒 X10: Max file size before aggressive recompression (5 MB)
  static const int _maxFileSizeBytes = 5 * 1024 * 1024;
  static const int _softImageSafetyNetBytes = 500 * 1024;
  static int _tempFileCounter = 0;

  static const Map<ImageCompressionPreset, _CompressionSpec> _presets = {
    ImageCompressionPreset.adPhoto: _CompressionSpec(
      minSize1: 1080,
      quality1: 72,
      targetMaxBytes: 200 * 1024,
      minSize2: 960,
      quality2: 62,
      minSize3: 840,
      quality3: 52,
    ),
    ImageCompressionPreset.directoryPhoto: _CompressionSpec(
      minSize1: 960,
      quality1: 68,
      targetMaxBytes: 170 * 1024,
      minSize2: 840,
      quality2: 58,
      minSize3: 720,
      quality3: 48,
    ),
    ImageCompressionPreset.directoryMenu: _CompressionSpec(
      minSize1: 720,
      quality1: 66,
      targetMaxBytes: 120 * 1024,
      minSize2: 640,
      quality2: 54,
      minSize3: 560,
      quality3: 46,
    ),
    ImageCompressionPreset.reviewPhoto: _CompressionSpec(
      minSize1: 840,
      quality1: 66,
      targetMaxBytes: 140 * 1024,
      minSize2: 720,
      quality2: 56,
      minSize3: 640,
      quality3: 46,
    ),
    ImageCompressionPreset.chatPhoto: _CompressionSpec(
      minSize1: 960,
      quality1: 65,
      targetMaxBytes: 140 * 1024,
      minSize2: 800,
      quality2: 54,
      minSize3: 680,
      quality3: 46,
    ),
    ImageCompressionPreset.avatar: _CompressionSpec(
      minSize1: 480,
      quality1: 72,
      targetMaxBytes: 65 * 1024,
      minSize2: 400,
      quality2: 60,
      minSize3: 320,
      quality3: 50,
    ),
    ImageCompressionPreset.document: _CompressionSpec(
      minSize1: 1200,
      quality1: 72,
      targetMaxBytes: 220 * 1024,
      minSize2: 1080,
      quality2: 62,
      minSize3: 960,
      quality3: 52,
    ),
  };

  /// Пресет сжатия для «витринных» фото — тех, которые пользователь потом
  /// разглядывает в полный экран (объявления, отзывы). Значения сохранены для
  /// обратной совместимости; новые вызовы используют [compressForPreset].
  static const int galleryPhotoQuality = 80;
  static const int galleryPhotoMinSize = 1080;

  static Future<String> _buildTempJpgPath(String tag) async {
    final tempDir = await getTemporaryDirectory();
    _tempFileCounter = (_tempFileCounter + 1) % 1000000;
    return p.join(
      tempDir.path,
      '${DateTime.now().microsecondsSinceEpoch}_${_tempFileCounter}_iqcomp_$tag.jpg',
    );
  }

  /// Безопасно удаляет временный файл, только если он отличается от исходного.
  static Future<void> deleteTempFileIfDifferent(File? candidate, File original) async {
    if (candidate == null || candidate.path == original.path) return;
    try {
      if (await candidate.exists()) {
        await candidate.delete();
      }
    } catch (e) {
      debugPrint('FileService: Failed to delete temp file ${candidate.path}: $e');
    }
  }

  /// Upload a file to Firebase Storage and return the Task for cancellation support
  static UploadTask uploadFileWithTask(File file, String folder, {String? customFileName}) {
    if (uploadFileWithTaskOverride != null) {
      return uploadFileWithTaskOverride!(file, folder, customFileName: customFileName);
    }
    final String extension = p.extension(file.path).toLowerCase();
    final String fileName = customFileName ?? '${DateTime.now().millisecondsSinceEpoch}$extension';
    final Reference ref = _storage.ref().child(folder).child(fileName);

    // 🔒 Set content-type metadata to prevent "application/octet-stream" playback failures
    String? contentType;
    if (extension == '.m4a') {
      contentType = 'audio/mp4';
    } else if (extension == '.mp4') {
      contentType = 'video/mp4';
    } else if (extension == '.mp3') {
      contentType = 'audio/mpeg';
    } else if (extension == '.wav') {
      contentType = 'audio/wav';
    } else if (extension == '.jpg' || extension == '.jpeg') {
      contentType = 'image/jpeg';
    } else if (extension == '.png') {
      contentType = 'image/png';
    } else if (extension == '.gif') {
      contentType = 'image/gif';
    } else if (extension == '.webp') {
      contentType = 'image/webp';
    }

    final metadata = contentType != null
        ? SettableMetadata(
            contentType: contentType,
            cacheControl: 'public, max-age=31536000',
          )
        : null;
    return ref.putFile(file, metadata);
  }

  /// Upload a file and get URL — with retry logic (3 attempts, exponential backoff)
  /// Works reliably on 3G/4G and weak Wi-Fi connections.
  static Future<String?> uploadFile(
    File file,
    String folder, {
    int maxRetries = 3,
    void Function(double progress, int attempt)? onProgress,
  }) async {
    // 🔒 X10: If an image exceeds the soft safety net, compress it before upload.
    // Only for images — FlutterImageCompress can't process video files, so
    // running it on an oversized video just fails silently and wastes time.
    File fileToUpload = file;
    final createdTempFiles = <File>[];
    final fileSize = await file.length();
    const imageExtensions = {'.jpg', '.jpeg', '.png', '.gif', '.webp'};
    final isImage = imageExtensions.contains(p.extension(file.path).toLowerCase());

    try {
      if (isImage && fileSize > _softImageSafetyNetBytes) {
        debugPrint('FileService: Image exceeds soft cap (${fileSize ~/ 1024}KB), applying smart safety-net compression...');
        final compressed = await compressForPreset(file, ImageCompressionPreset.adPhoto);
        if (compressed.path != file.path) {
          createdTempFiles.add(compressed);
          fileToUpload = compressed;
        }
        final afterSafetyNet = await fileToUpload.length();
        if (afterSafetyNet > _maxFileSizeBytes) {
          debugPrint('FileService: File still too large (${afterSafetyNet ~/ 1024}KB), applying emergency compression...');
          final emergency = await compressImageAggressive(fileToUpload);
          if (emergency != null && emergency.path != file.path) {
            createdTempFiles.add(emergency);
            fileToUpload = emergency;
          }
        }
      }

      for (int attempt = 1; attempt <= maxRetries; attempt++) {
        try {
          debugPrint('FileService: Uploading ${p.basename(fileToUpload.path)} (attempt $attempt/$maxRetries)...');
          final task = uploadFileWithTask(fileToUpload, folder);

          // Track upload progress per attempt
          task.snapshotEvents.listen((snapshot) {
            if (snapshot.totalBytes > 0 && onProgress != null) {
              final progress = snapshot.bytesTransferred / snapshot.totalBytes;
              onProgress(progress, attempt);
            }
          });

          final snapshot = await task.timeout(
            const Duration(seconds: 90),
            onTimeout: () => throw Exception('Upload timeout after 90s'),
          );
          final url = await snapshot.ref.getDownloadURL();
          debugPrint('FileService: Upload success (attempt $attempt): $url');
          return url;
        } catch (e, stack) {
          debugPrint('FileService: Upload attempt $attempt failed: $e');
          AnalyticsService.logStoragePermissionError(e, stack, folder);
          if (attempt < maxRetries) {
            // Exponential backoff: 2s, 4s, 8s
            final delay = Duration(seconds: 2 * attempt);
            debugPrint('FileService: Retrying in ${delay.inSeconds}s...');
            await Future.delayed(delay);
          }
        }
      }
      debugPrint('FileService: All $maxRetries upload attempts failed.');
      return null;
    } finally {
      for (final temp in createdTempFiles) {
        await deleteTempFileIfDifferent(temp, file);
      }
    }
  }

  /// Upload a file for chat
  static Future<String?> uploadChatFile(File file) async {
    return uploadFile(file, 'chats');
  }

  /// Умное адаптивное сжатие до 3 проходов под заданный пресет:
  /// - никогда не раздувает уже маленький JPEG;
  /// - удаляет проигравшие промежуточные файлы;
  /// - сохраняет JPEG-формат и убирает EXIF (`keepExif: false`).
  static Future<File> compressForPreset(
    File file,
    ImageCompressionPreset preset,
  ) async {
    final spec = _presets[preset]!;
    final origBytes = await file.length();
    final ext = p.extension(file.path).toLowerCase();
    final isJpeg = ext == '.jpg' || ext == '.jpeg';

    File? best = await compressImage(
      file,
      quality: spec.quality1,
      minWidth: spec.minSize1,
      minHeight: spec.minSize1,
    );
    int bestBytes = best != null ? await best.length() : origBytes;

    if (bestBytes > spec.targetMaxBytes) {
      final pass2 = await compressImage(
        file,
        quality: spec.quality2,
        minWidth: spec.minSize2,
        minHeight: spec.minSize2,
      );
      if (pass2 != null) {
        final pass2Bytes = await pass2.length();
        if (pass2Bytes < bestBytes) {
          await deleteTempFileIfDifferent(best, file);
          best = pass2;
          bestBytes = pass2Bytes;
        } else {
          await deleteTempFileIfDifferent(pass2, file);
        }
      }
    }

    final hardTarget = (spec.targetMaxBytes * 1.35).round();
    if (bestBytes > hardTarget) {
      final pass3 = await compressImage(
        file,
        quality: spec.quality3,
        minWidth: spec.minSize3,
        minHeight: spec.minSize3,
      );
      if (pass3 != null) {
        final pass3Bytes = await pass3.length();
        if (pass3Bytes < bestBytes) {
          await deleteTempFileIfDifferent(best, file);
          best = pass3;
          bestBytes = pass3Bytes;
        } else {
          await deleteTempFileIfDifferent(pass3, file);
        }
      }
    }

    if (isJpeg && origBytes <= bestBytes && origBytes <= hardTarget) {
      await deleteTempFileIfDifferent(best, file);
      debugPrint(
        '[FileService] Compressed (${preset.name}): ${origBytes ~/ 1024}KB -> ${origBytes ~/ 1024}KB (kept original)',
      );
      return file;
    }

    final result = best ?? file;
    final finalBytes = await result.length();
    debugPrint(
      '[FileService] Compressed (${preset.name}): ${origBytes ~/ 1024}KB -> ${finalBytes ~/ 1024}KB',
    );
    return result;
  }

  /// Image compression — standard quality (~100-200 KB)
  ///
  /// Значения по умолчанию (45 / 1024) намеренно оставлены прежними для
  /// обратной совместимости; для целевых сценариев используйте [compressForPreset].
  static Future<File?> compressImage(
    File file, {
    int quality = 45,
    int minWidth = 1024,
    int minHeight = 1024,
  }) async {
    try {
      final targetPath = await _buildTempJpgPath('std');

      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        targetPath,
        minWidth: minWidth,
        minHeight: minHeight,
        quality: quality,
        autoCorrectionAngle: true,
        keepExif: false,
        format: CompressFormat.jpeg,
      );

      return result != null ? File(result.path) : null;
    } catch (e) {
      debugPrint('FileService: Error compressing image: $e');
      return null;
    }
  }

  /// Emergency aggressive compression for oversized files (quality 20, 512px)
  static Future<File?> compressImageAggressive(File file) async {
    try {
      final targetPath = await _buildTempJpgPath('emergency');

      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        targetPath,
        minWidth: 512,
        minHeight: 512,
        quality: 20,
        autoCorrectionAngle: true,
        keepExif: false,
        format: CompressFormat.jpeg,
      );

      return result != null ? File(result.path) : null;
    } catch (e) {
      debugPrint('FileService: Error in aggressive compression: $e');
      return null;
    }
  }

  /// Delete a file from Firebase Storage
  static Future<void> deleteFile(String url) async {
    try {
      final Reference ref = _storage.refFromURL(url);
      await ref.delete();
    } catch (e) {
      debugPrint('FileService: Error deleting file: $e');
    }
  }

  /// Bulk delete files
  static Future<void> deleteMultipleFiles(List<String> urls) async {
    for (final url in urls) {
      await deleteFile(url);
    }
  }

  // Test hook to override upload results
  static Future<List<String>> Function(List<File> files, String folder)? mockUploadMultipleFiles;

  /// Upload multiple files and return URLs
  static Future<List<String>> uploadMultipleFiles(List<File> files, String folder) async {
    if (mockUploadMultipleFiles != null) {
      return mockUploadMultipleFiles!(files, folder);
    }
    List<String> urls = [];
    for (var file in files) {
      final url = await uploadFile(file, folder);
      if (url != null) urls.add(url);
    }
    return urls;
  }
}
