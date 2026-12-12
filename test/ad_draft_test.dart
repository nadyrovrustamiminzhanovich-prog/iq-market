import 'package:flutter_test/flutter_test.dart';
import 'package:iqmarket/services/ad_draft_service.dart';

void main() {
  group('AdDraftData & AdDraftService', () {
    test('hasMeaningfulContent ignores untouched default form with prefilled phone', () {
      const untouched = AdDraftData(
        phone: '+7 (700) 123-45-67',
        location: 'Чунджа',
        category: 'all',
      );
      expect(untouched.hasMeaningfulContent, isFalse);

      expect(const AdDraftData(title: 'Велосипед').hasMeaningfulContent, isTrue);
      expect(const AdDraftData(subCategory: 'cars').hasMeaningfulContent, isTrue);
      expect(const AdDraftData(bargainAvailable: true).hasMeaningfulContent, isTrue);
      expect(const AdDraftData(imagePaths: ['/tmp/a.jpg']).hasMeaningfulContent, isTrue);
    });

    test('encodeDraft and decodeDraft round-trip all fields including specs and toggles', () {
      const original = AdDraftData(
        title: 'Toyota Camry 70',
        description: 'Состояние отличное',
        price: '12 500 000',
        isNegotiablePrice: false,
        phone: '+7 (701) 555-44-33',
        category: 'Авто',
        subCategory: 'cars',
        isCategoryUserOverridden: true,
        location: 'Чунджа',
        condition: 'Б/у',
        bargainAvailable: true,
        canExchange: true,
        hasDelivery: false,
        imagePaths: ['/tmp/1.jpg', '/tmp/2.jpg'],
        videoPath: '/tmp/clip.mp4',
        carBrand: 'Toyota',
        carModel: 'Camry',
        carYear: '2020',
        carMileage: '75000',
      );

      final encoded = AdDraftService.encodeDraft(original);
      final decoded = AdDraftService.decodeDraft(encoded);

      expect(decoded, isNotNull);
      expect(decoded!.title, 'Toyota Camry 70');
      expect(decoded.description, 'Состояние отличное');
      expect(decoded.price, '12 500 000');
      expect(decoded.category, 'Авто');
      expect(decoded.subCategory, 'cars');
      expect(decoded.isCategoryUserOverridden, isTrue);
      expect(decoded.bargainAvailable, isTrue);
      expect(decoded.canExchange, isTrue);
      expect(decoded.hasDelivery, isFalse);
      expect(decoded.imagePaths, ['/tmp/1.jpg', '/tmp/2.jpg']);
      expect(decoded.videoPath, '/tmp/clip.mp4');
      expect(decoded.carBrand, 'Toyota');
      expect(decoded.carModel, 'Camry');
      expect(decoded.carYear, '2020');
      expect(decoded.carMileage, '75000');
    });

    test('decodeDraft stays backwards-compatible with legacy draft JSON', () {
      const legacyJson = '''
      {
        "title": "Старый черновик",
        "desc": "Описание",
        "price": "",
        "negotiable": true,
        "phone": "+7 (777) 111-22-33",
        "cat": "Электроника",
        "loc": "Чунджа",
        "cond": "Новый",
        "images": ["/tmp/old.jpg"],
        "video": null
      }
      ''';

      final decoded = AdDraftService.decodeDraft(legacyJson);
      expect(decoded, isNotNull);
      expect(decoded!.title, 'Старый черновик');
      expect(decoded.isNegotiablePrice, isTrue);
      expect(decoded.price, '');
      expect(decoded.subCategory, isNull);
      expect(decoded.bargainAvailable, isFalse);
      expect(decoded.imagePaths, ['/tmp/old.jpg']);
    });

    test('decodeDraft safely returns null on corrupt or empty JSON', () {
      expect(AdDraftService.decodeDraft(null), isNull);
      expect(AdDraftService.decodeDraft(''), isNull);
      expect(AdDraftService.decodeDraft('{broken json'), isNull);
      expect(AdDraftService.decodeDraft('["not", "a", "map"]'), isNull);
      expect(
        AdDraftService.decodeDraft('{"phone": "+7 700 000 00 00", "cat": "all"}'),
        isNull,
      );
    });
  });
}
