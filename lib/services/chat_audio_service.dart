import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

/// Сервис генерации и воспроизведения системных звуков чата (тап, отправка).
class ChatAudioService {
  static Future<void> playTapSound() async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/tap.wav');
      if (!await file.exists()) {
        const sampleRate = 22050;
        const durationMs = 80;
        const totalSamples = sampleRate * durationMs ~/ 1000;
        const bytesPerSample = 2;
        const subChunk2Size = totalSamples * bytesPerSample;
        const chunkSize = 36 + subChunk2Size;

        final header = ByteData(44);
        header.setUint8(0, 0x52);
        header.setUint8(1, 0x49);
        header.setUint8(2, 0x46);
        header.setUint8(3, 0x46);
        header.setUint32(4, chunkSize, Endian.little);
        header.setUint8(8, 0x57);
        header.setUint8(9, 0x41);
        header.setUint8(10, 0x56);
        header.setUint8(11, 0x45);
        header.setUint8(12, 0x66);
        header.setUint8(13, 0x6d);
        header.setUint8(14, 0x74);
        header.setUint8(15, 0x20);
        header.setUint32(16, 16, Endian.little);
        header.setUint16(20, 1, Endian.little);
        header.setUint16(22, 1, Endian.little);
        header.setUint32(24, sampleRate, Endian.little);
        header.setUint32(28, sampleRate * bytesPerSample, Endian.little);
        header.setUint16(32, bytesPerSample, Endian.little);
        header.setUint16(34, 16, Endian.little);
        header.setUint8(36, 0x64);
        header.setUint8(37, 0x61);
        header.setUint8(38, 0x74);
        header.setUint8(39, 0x61);
        header.setUint32(40, subChunk2Size, Endian.little);

        final data = Int16List(totalSamples);
        const frequency = 880.0;
        for (int i = 0; i < totalSamples; i++) {
          final t = i / sampleRate;
          final envelope = (totalSamples - i) / totalSamples;
          data[i] = (math.sin(2 * math.pi * frequency * t) * 32767 * 0.3 * envelope).toInt();
        }

        final buffer = BytesBuilder();
        buffer.add(header.buffer.asUint8List());
        buffer.add(data.buffer.asUint8List());
        await file.writeAsBytes(buffer.toBytes());
      }

      final tapPlayer = AudioPlayer();
      await tapPlayer.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.assistanceSonification,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
        ),
      ));
      await tapPlayer.play(DeviceFileSource(file.path));
      Future.delayed(const Duration(milliseconds: 500), () => tapPlayer.dispose());
    } catch (e) {
      debugPrint('Error playing tap sound: $e');
    }
  }

  static Future<void> playSentSound() async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/sent.wav');
      if (!await file.exists()) {
        const sampleRate = 22050;
        const durationMs = 80;
        const totalSamples = sampleRate * durationMs ~/ 1000;
        const bytesPerSample = 2;
        const subChunk2Size = totalSamples * bytesPerSample;
        const chunkSize = 36 + subChunk2Size;

        final header = ByteData(44);
        header.setUint8(0, 0x52);
        header.setUint8(1, 0x49);
        header.setUint8(2, 0x46);
        header.setUint8(3, 0x46);
        header.setUint32(4, chunkSize, Endian.little);
        header.setUint8(8, 0x57);
        header.setUint8(9, 0x41);
        header.setUint8(10, 0x56);
        header.setUint8(11, 0x45);
        header.setUint8(12, 0x66);
        header.setUint8(13, 0x6d);
        header.setUint8(14, 0x74);
        header.setUint8(15, 0x20);
        header.setUint32(16, 16, Endian.little);
        header.setUint16(20, 1, Endian.little);
        header.setUint16(22, 1, Endian.little);
        header.setUint32(24, sampleRate, Endian.little);
        header.setUint32(28, sampleRate * bytesPerSample, Endian.little);
        header.setUint16(32, bytesPerSample, Endian.little);
        header.setUint16(34, 16, Endian.little);
        header.setUint8(36, 0x64);
        header.setUint8(37, 0x61);
        header.setUint8(38, 0x74);
        header.setUint8(39, 0x61);
        header.setUint32(40, subChunk2Size, Endian.little);

        final data = Int16List(totalSamples);
        const frequency = 1200.0;
        for (int i = 0; i < totalSamples; i++) {
          final t = i / sampleRate;
          final envelope = math.pow((totalSamples - i) / totalSamples, 2);
          data[i] = (math.sin(2 * math.pi * frequency * t) * 32767 * 0.25 * envelope).toInt();
        }

        final buffer = BytesBuilder();
        buffer.add(header.buffer.asUint8List());
        buffer.add(data.buffer.asUint8List());
        await file.writeAsBytes(buffer.toBytes());
      }

      final sentPlayer = AudioPlayer();
      await sentPlayer.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.assistanceSonification,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
        ),
      ));
      await sentPlayer.play(DeviceFileSource(file.path));
      Future.delayed(const Duration(milliseconds: 500), () => sentPlayer.dispose());
    } catch (e) {
      debugPrint('Error playing sent sound: $e');
    }
  }

  static Future<void> playVoiceMessage({
    required AudioPlayer player,
    required String id,
    required String url,
    required String? localPath,
  }) async {
    await player.stop();
    await player.setAudioContext(AudioContext(
      android: const AudioContextAndroid(
        isSpeakerphoneOn: true,
        stayAwake: true,
        contentType: AndroidContentType.music,
        usageType: AndroidUsageType.media,
        audioFocus: AndroidAudioFocus.gain,
      ),
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playback,
        options: {
          AVAudioSessionOptions.mixWithOthers,
        },
      ),
    ));
    await player.setVolume(1.0);

    bool playLocal = false;
    if (localPath != null && await File(localPath).exists()) {
      playLocal = true;
    }

    if (playLocal) {
      debugPrint('Playing local voice file: $localPath');
      await player.play(DeviceFileSource(localPath!));
    } else if (url.startsWith('http')) {
      await player.play(UrlSource(url));
    } else {
      await player.play(DeviceFileSource(url));
    }
  }
}
