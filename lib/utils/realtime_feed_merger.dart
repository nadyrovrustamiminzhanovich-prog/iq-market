import 'package:iqmarket/models/ad_model.dart';

class RealtimeMergeResult {
  final List<AdModel> items;
  final bool hasChanges;

  const RealtimeMergeResult({
    required this.items,
    required this.hasChanges,
  });
}

/// Безопасное слияние окна realtime-подписки Firestore (limit N) с уже загруженной
/// бесконечной лентой: добавляет новые, обновляет изменённые и мгновенно убирает
/// удалённые/архивированные объявления, НЕ удаляя те, что просто вытолкнулись за пределы
/// 20-элементного окна из-за появления нового объявления.
class RealtimeFeedMerger {
  const RealtimeFeedMerger._();

  static RealtimeMergeResult merge({
    required List<AdModel> currentItems,
    required List<AdModel> windowAds,
    required List<AdModel> removedAds,
    required int windowLimit,
    DateTime? oldestWindowTimestamp,
  }) {
    final List<AdModel> updatedList = List<AdModel>.from(currentItems);
    bool hasChanges = false;

    final DateTime? oldestInWindowTs = oldestWindowTimestamp ??
        ((windowAds.length >= windowLimit && windowAds.isNotEmpty)
            ? windowAds.last.timestamp
            : null);
    final Set<String> windowIds = windowAds.map((a) => a.id).toSet();

    for (final removed in removedAds) {
      if (windowIds.contains(removed.id)) continue;
      final bool isGenuineRemoval = oldestInWindowTs == null ||
          removed.timestamp.isAfter(oldestInWindowTs);
      if (!isGenuineRemoval) continue;

      final beforeLen = updatedList.length;
      updatedList.removeWhere((a) => a.id == removed.id);
      if (updatedList.length != beforeLen) {
        hasChanges = true;
      }
    }

    final List<AdModel> newAds = [];
    for (final ad in windowAds) {
      final existingIdx = updatedList.indexWhere((a) => a.id == ad.id);
      if (existingIdx == -1) {
        newAds.add(ad);
      } else {
        final existing = updatedList[existingIdx];
        if (ad.timestamp.isAfter(existing.timestamp)) {
          updatedList.removeAt(existingIdx);
          newAds.add(ad);
          hasChanges = true;
        } else if (existing.price != ad.price ||
            existing.title != ad.title ||
            existing.description != ad.description ||
            existing.images.length != ad.images.length ||
            existing.active != ad.active ||
            existing.status != ad.status ||
            existing.views != ad.views ||
            existing.location != ad.location) {
          updatedList[existingIdx] = ad;
          hasChanges = true;
        }
      }
    }

    if (newAds.isNotEmpty) {
      updatedList.insertAll(0, newAds);
      hasChanges = true;
    }

    return RealtimeMergeResult(items: updatedList, hasChanges: hasChanges);
  }
}
