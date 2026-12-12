import 'dart:io';

/// Единая запись фото в форме подачи/редактирования объявления:
/// либо уже загруженный сетевой URL, либо новый локальный файл.
class AdPhotoEntry {
  final String? networkUrl;
  final File? localFile;

  const AdPhotoEntry.network(String url)
      : networkUrl = url,
        localFile = null;

  const AdPhotoEntry.local(File file)
      : localFile = file,
        networkUrl = null;

  bool get isNetwork => networkUrl != null;
  bool get isLocal => localFile != null;
  String get stableKey => isNetwork ? 'net:$networkUrl' : 'loc:${localFile!.path}';
  String get previewSource => isNetwork ? networkUrl! : localFile!.path;
}

/// Чистые операции перестановки и слияния порядка фото (обложка всегда под индексом 0).
class AdPhotoOrderHelper {
  const AdPhotoOrderHelper._();

  static List<T> reorder<T>(List<T> items, int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= items.length) return List<T>.from(items);
    if (newIndex < 0 || newIndex > items.length) return List<T>.from(items);
    final updated = List<T>.from(items);
    int target = newIndex;
    if (target > oldIndex) target -= 1;
    if (target < 0 || target >= updated.length) return updated;
    final moved = updated.removeAt(oldIndex);
    updated.insert(target, moved);
    return updated;
  }

  static List<T> moveToFront<T>(List<T> items, int index) {
    if (index <= 0 || index >= items.length) return List<T>.from(items);
    final updated = List<T>.from(items);
    final chosen = updated.removeAt(index);
    updated.insert(0, chosen);
    return updated;
  }

  static List<String> buildOrderedSlots(List<AdPhotoEntry> photos) {
    final slots = <String>[];
    int localIdx = 0;
    for (final entry in photos) {
      if (entry.isNetwork) {
        slots.add('net:${entry.networkUrl}');
      } else {
        slots.add('new:$localIdx');
        localIdx++;
      }
    }
    return slots;
  }

  static List<String> mergeOrderedImages({
    required List<String>? orderedSlots,
    required List<String>? existingImages,
    required List<String> uploadedNewUrls,
  }) {
    if (orderedSlots == null || orderedSlots.isEmpty) {
      return [...(existingImages ?? const <String>[]), ...uploadedNewUrls];
    }

    final result = <String>[];
    final usedNewIndices = <int>{};

    for (final slot in orderedSlots) {
      if (slot.startsWith('net:')) {
        final url = slot.substring(4);
        if (url.isNotEmpty) result.add(url);
      } else if (slot.startsWith('new:')) {
        final idx = int.tryParse(slot.substring(4));
        if (idx != null && idx >= 0 && idx < uploadedNewUrls.length) {
          result.add(uploadedNewUrls[idx]);
          usedNewIndices.add(idx);
        }
      }
    }

    // Добираем оставшиеся загруженные URL (например, автообложку из видео при отсутствии фото)
    for (int i = 0; i < uploadedNewUrls.length; i++) {
      if (!usedNewIndices.contains(i)) {
        result.add(uploadedNewUrls[i]);
      }
    }

    return result;
  }
}
