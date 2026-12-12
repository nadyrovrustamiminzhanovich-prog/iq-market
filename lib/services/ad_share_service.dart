import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/deep_link_service.dart';

/// Подготовленное к отправке в мессенджеры изображение с гарантированным именем и MIME-типом.
class PreparedShareImage {
  final XFile file;
  final String fileName;

  const PreparedShareImage({
    required this.file,
    required this.fileName,
  });
}

/// Сервис подготовки и отправки объявления (первое фото + текст + глубокая ссылка).
class AdShareService {
  static String sanitizeFileSlug(String raw) {
    final sanitized = raw.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (sanitized.isEmpty) return 'ad';
    return sanitized.length > 40 ? sanitized.substring(0, 40) : sanitized;
  }

  static String? detectImageExtensionFromBytes(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'jpg';
    }
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    return null;
  }

  static String? firstValidImageUrl(List<String> images) {
    for (final raw in images) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }

  /// Подготавливает первое фото объявления в чистый JPEG (с исправлением EXIF-поворота),
  /// чтобы WhatsApp, Telegram и iOS Share Sheet не принимали файл из кэша за стикер или документ.
  static Future<PreparedShareImage?> prepareShareImage(AdModel ad) async {
    try {
      final firstUrl = firstValidImageUrl(ad.images);
      if (firstUrl == null) return null;

      final tempDir = await getTemporaryDirectory();
      final slug = sanitizeFileSlug(ad.id);

      File? sourceFile;
      if (firstUrl.startsWith('http://') || firstUrl.startsWith('https://')) {
        try {
          final cached = await DefaultCacheManager()
              .getSingleFile(firstUrl)
              .timeout(const Duration(seconds: 7));
          if (await cached.exists() && await cached.length() > 0) {
            sourceFile = cached;
          }
        } catch (e) {
          debugPrint('[AdShareService] CacheManager download failed: $e');
        }

        if (sourceFile == null) {
          try {
            final resp = await http
                .get(Uri.parse(firstUrl))
                .timeout(const Duration(seconds: 7));
            if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
              final rawFile = File(p.join(tempDir.path, 'iqmarket_raw_$slug.tmp'));
              await rawFile.writeAsBytes(resp.bodyBytes, flush: true);
              sourceFile = rawFile;
            }
          } catch (e) {
            debugPrint('[AdShareService] HTTP fallback download failed: $e');
          }
        }
      } else if (File(firstUrl).existsSync()) {
        sourceFile = File(firstUrl);
      }

      if (sourceFile == null ||
          !await sourceFile.exists() ||
          await sourceFile.length() == 0) {
        return null;
      }

      final jpgName = 'iqmarket_share_$slug.jpg';
      final jpgPath = p.join(tempDir.path, jpgName);

      try {
        final compressed = await FlutterImageCompress.compressAndGetFile(
          sourceFile.absolute.path,
          jpgPath,
          format: CompressFormat.jpeg,
          quality: 85,
          minWidth: 1200,
          minHeight: 1200,
          autoCorrectionAngle: true,
        );
        if (compressed != null) {
          final outFile = File(compressed.path);
          if (await outFile.exists() && await outFile.length() > 0) {
            return PreparedShareImage(
              file: XFile(
                outFile.path,
                mimeType: 'image/jpeg',
                name: jpgName,
              ),
              fileName: jpgName,
            );
          }
        }
      } catch (e) {
        debugPrint('[AdShareService] Image normalize/compress failed: $e');
      }

      final bytes = await sourceFile.readAsBytes();
      final ext = detectImageExtensionFromBytes(bytes);
      if (ext != null) {
        final fallbackName = 'iqmarket_share_$slug.$ext';
        final fallbackPath = p.join(tempDir.path, fallbackName);
        final fallbackFile = File(fallbackPath);
        await fallbackFile.writeAsBytes(bytes, flush: true);
        return PreparedShareImage(
          file: XFile(
            fallbackPath,
            mimeType: ext == 'png' ? 'image/png' : 'image/jpeg',
            name: fallbackName,
          ),
          fileName: fallbackName,
        );
      }

      return null;
    } catch (e) {
      debugPrint('[AdShareService] prepareShareImage error: $e');
      return null;
    }
  }

  /// Отправляет объявление через системный Share Sheet (фото + текст или резервно только текст).
  static Future<void> shareAd({
    required AdModel ad,
    required String lang,
    Rect? sharePositionOrigin,
  }) async {
    final text = DeepLinkService.formatShareMessage(ad: ad, lang: lang);
    final prepared = await prepareShareImage(ad);

    if (prepared != null) {
      try {
        await SharePlus.instance.share(
          ShareParams(
            text: text,
            subject: ad.title,
            title: ad.title,
            files: [prepared.file],
            fileNameOverrides: [prepared.fileName],
            sharePositionOrigin: sharePositionOrigin,
          ),
        );
        return;
      } catch (e) {
        debugPrint('[AdShareService] Share with file failed, falling back to text: $e');
      }
    }

    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          subject: ad.title,
          title: ad.title,
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
    } catch (e) {
      debugPrint('[AdShareService] Fallback text share failed: $e');
    }
  }
}
