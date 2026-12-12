import 'package:flutter_test/flutter_test.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/utils/realtime_feed_merger.dart';

void main() {
  AdModel makeAd(
    String id,
    DateTime ts, {
    String title = 'Товар',
    double price = 1000,
    String description = 'Описание',
  }) {
    return AdModel(
      id: id,
      title: title,
      description: description,
      price: price,
      category: 'Электроника',
      images: const [],
      userId: 'u1',
      userName: 'Продавец',
      userEmail: 'test@example.com',
      timestamp: ts,
      location: 'Чунджа',
    );
  }

  group('RealtimeFeedMerger.merge', () {
    final baseTime = DateTime(2026, 12, 12, 12, 0);

    test('inserts newly published ad at top and updates edited ads in-place', () {
      final ad1 = makeAd('ad_1', baseTime.subtract(const Duration(minutes: 10)), price: 1000);
      final ad2 = makeAd('ad_2', baseTime.subtract(const Duration(minutes: 20)), title: 'Старое');

      final brandNew = makeAd('ad_new', baseTime);
      final ad2Edited = makeAd(
        'ad_2',
        baseTime.subtract(const Duration(minutes: 20)),
        title: 'Новое название',
        description: 'Новое описание',
      );

      final res = RealtimeFeedMerger.merge(
        currentItems: [ad1, ad2],
        windowAds: [brandNew, ad1, ad2Edited],
        removedAds: const [],
        windowLimit: 20,
      );

      expect(res.hasChanges, isTrue);
      expect(res.items.map((a) => a.id).toList(), ['ad_new', 'ad_1', 'ad_2']);
      expect(res.items[2].title, 'Новое название');
      expect(res.items[2].description, 'Новое описание');
    });

    test('immediately removes genuinely deleted/archived ad inside full 20-item window', () {
      // Строим полное окно из 20 объявлений (минуты 1..20)
      final current = List.generate(
        20,
        (i) => makeAd('ad_$i', baseTime.subtract(Duration(minutes: i + 1))),
      );

      // Удалено ad_5 (свежее последнего ad_19 в окне)
      final deletedAd5 = current[5];
      final windowWithoutAd5 = current.where((a) => a.id != 'ad_5').toList();

      final res = RealtimeFeedMerger.merge(
        currentItems: current,
        windowAds: windowWithoutAd5,
        removedAds: [deletedAd5],
        windowLimit: 20,
        oldestWindowTimestamp: windowWithoutAd5.last.timestamp,
      );

      expect(res.hasChanges, isTrue);
      expect(res.items.any((a) => a.id == 'ad_5'), isFalse);
      expect(res.items.length, 19);
    });

    test('does NOT falsely remove ad_20 when pushed to #21 by a brand-new ad', () {
      final current = List.generate(
        20,
        (i) => makeAd('ad_$i', baseTime.subtract(Duration(minutes: i + 1))),
      );
      final brandNew = makeAd('ad_new', baseTime);

      // Из-за ad_new старое ad_19 (самое нижнее) выпало из окна limit(20),
      // поэтому Firestore шлёт для него DocumentChangeType.removed!
      final newWindow = [brandNew, ...current.take(19)];
      final pushedOut = current[19];

      final res = RealtimeFeedMerger.merge(
        currentItems: current,
        windowAds: newWindow,
        removedAds: [pushedOut],
        windowLimit: 20,
        oldestWindowTimestamp: newWindow.last.timestamp,
      );

      expect(res.hasChanges, isTrue);
      expect(res.items.first.id, 'ad_new');
      // ad_19 осталось в ленте, а не исчезло!
      expect(res.items.any((a) => a.id == 'ad_19'), isTrue);
      expect(res.items.length, 21);
    });
  });
}
