import 'package:flutter_test/flutter_test.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/search_service.dart';
import 'package:iqmarket/utils/fuzzy_matcher.dart';
import 'package:iqmarket/utils/search_normalizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await SearchNormalizer.ensureLoaded();
  });

  AdModel makeAd({
    required String id,
    required String title,
    String description = '',
    String category = 'Электроника',
    String location = 'Чунджа',
    DateTime? timestamp,
    Map<String, dynamic>? extraFields,
  }) {
    return AdModel(
      id: id,
      title: title,
      description: description,
      price: 10000,
      category: category,
      images: const [],
      userId: 'u1',
      userName: 'Продавец',
      userEmail: 'test@example.com',
      timestamp: timestamp ?? DateTime(2026, 12, 12),
      location: location,
      extraFields: extraFields,
    );
  }

  group('FuzzyMatcher accuracy & cross-language support', () {
    test('does NOT match unrelated ads containing prepositions like "в", "с", "и", "на"', () {
      expect(
        FuzzyMatcher.isMatch('телевизор', 'Продам корову в отличном состоянии'),
        isFalse,
      );
      expect(
        FuzzyMatcher.isMatch('велосипед', 'Сдам комнату с ремонтом и мебелью на долгий срок'),
        isFalse,
      );
      expect(
        FuzzyMatcher.isMatch('холодильник', 'Продаю из дома от хозяина по хорошей цене'),
        isFalse,
      );
    });

    test('matches across Russian, Kazakh, Uyghur, and Latin synonyms/translit', () {
      expect(FuzzyMatcher.isMatch('айфон 15', 'iPhone 15 Pro Max 256GB'), isTrue);
      expect(FuzzyMatcher.isMatch('тойота камри', 'Продам Toyota Camry 70'), isTrue);
      expect(FuzzyMatcher.isMatch('квартира', 'Пәтер сатылады орталықта'), isTrue);
      expect(FuzzyMatcher.isMatch('баран', 'Қой сатылады семіз'), isTrue);
    });

    test('preserves typo and prefix tolerance without short-word false positives', () {
      expect(FuzzyMatcher.isMatch('мтарас', 'Матрас ортопедический'), isTrue);
      expect(FuzzyMatcher.isMatch('телефо', 'Телефон Samsung Galaxy'), isTrue);
      expect(FuzzyMatcher.isMatch('дом в Чундже', 'Продам дом Чунджа'), isTrue);
    });
  });

  group('SearchService.filterAndRankCandidates', () {
    test('searches inside extraFields and localized category/subcategory names', () {
      final carAd = makeAd(
        id: 'car_1',
        title: 'Срочно продам машину',
        category: 'Авто',
        extraFields: {
          'subCategory': 'cars',
          'carBrand': 'Toyota',
          'carModel': 'Camry',
          'carYear': '2020',
        },
      );
      final otherAd = makeAd(
        id: 'cow_1',
        title: 'Продам корову в хорошем состоянии',
        category: 'Малбазар',
      );

      final res1 = SearchService.filterAndRankCandidates([carAd, otherAd], 'Toyota Camry');
      expect(res1.map((e) => e.id), ['car_1']);

      final res2 = SearchService.filterAndRankCandidates([carAd, otherAd], 'тойота 2020');
      expect(res2.map((e) => e.id), ['car_1']);

      final res3 = SearchService.filterAndRankCandidates([carAd, otherAd], 'легковые');
      expect(res3.map((e) => e.id), ['car_1']);
    });

    test('ranks title matches above description-only mentions even across languages', () {
      final descOnly = makeAd(
        id: 'desc_only',
        title: 'Защитное стекло и чехол',
        description: 'Подходит на iPhone 15 и 15 Pro',
        timestamp: DateTime(2026, 12, 12, 18, 0), // свежее по дате
      );
      final titleMatch = makeAd(
        id: 'title_match',
        title: 'iPhone 15 Pro 256GB',
        description: 'В идеальном состоянии',
        timestamp: DateTime(2026, 12, 10, 10, 0),
      );

      final ranked = SearchService.filterAndRankCandidates([descOnly, titleMatch], 'айфон 15');
      expect(ranked.map((e) => e.id).toList(), ['title_match', 'desc_only']);
    });

    test('respects sortBy == oldest', () {
      final older = makeAd(
        id: 'older',
        title: 'Велосипед горный',
        timestamp: DateTime(2026, 12, 1),
      );
      final newer = makeAd(
        id: 'newer',
        title: 'Велосипед',
        timestamp: DateTime(2026, 12, 12),
      );

      final rankedOldest = SearchService.filterAndRankCandidates(
        [newer, older],
        'велосипед',
        sortBy: 'oldest',
      );
      expect(rankedOldest.map((e) => e.id).toList(), ['older', 'newer']);
    });
  });
}
